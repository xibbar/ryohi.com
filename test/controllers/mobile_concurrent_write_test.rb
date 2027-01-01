require 'test_helper'

class MobileConcurrentWriteTest < ActionDispatch::IntegrationTest
  # The two independent PostgreSQL connections must see committed setup data.
  self.use_transactional_tests = false

  test '同時送信でも出張と交通費を一度だけ保存する' do
    user = create(:user)
    user.update!(state: 'active')
    company = create(:company, user: user)
    employee = create(:employee, company: company)
    rate = create(:daily_allowance, company: company)
    client = Doorkeeper::Application.create!(name: '同期テスト', confidential: false,
      scopes: 'travel:read travel:write', redirect_uri: 'https://app.example.test/concurrent')
    token = Doorkeeper::AccessToken.create!(application: client, resource_owner_id: user.id,
                                            scopes: 'travel:write', expires_in: 900)
    headers = { 'Authorization' => "Bearer #{token.plaintext_token}", 'Idempotency-Key' => SecureRandom.uuid }
    item = { section: '東京〜仙台', way: '新幹線', round: true, price: 22_400 }
    body = { date: '2026-12-16', employee_id: employee.id, daily_allowance_id: rate.id,
             days: 1, business: '商談', destination: '仙台', trip_expenses: [item] }

    race('/api/v1/schedules', body, headers)
    assert_equal 1, employee.schedules.count
    trip = employee.schedules.first
    assert_equal 1, trip.trip_expenses.count
    race("/api/v1/schedules/#{trip.id}/trip_expenses", item, headers)
    assert_equal 2, trip.trip_expenses.count
    assert_equal 2, MobileSubmission.where(user_id: user.id).count
  ensure
    employee&.schedules&.destroy_all
    rate&.delete
    employee&.really_destroy!
    company&.delete
    user&.delete
    client&.delete
  end

  private

  def race(path, body, headers)
    ready = Queue.new
    start = Queue.new
    workers = 2.times.map do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          session = ActionDispatch::Integration::Session.new(Rails.application)
          ready << connection.object_id
          start.pop
          session.post path, params: body, headers: headers.dup, as: :json
          [session.response.status, session.response.body]
        end
      end
    end
    ids = 2.times.map { ready.pop(timeout: 10) }
    2.times { start << true }
    results = workers.map(&:value)
    assert_equal 2, ids.compact.uniq.length
    assert_equal [201, 201], results.map(&:first)
    assert_equal results.first.last, results.last.last
  end
end
