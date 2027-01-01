require 'test_helper'

class MobileApiTest < ActionDispatch::IntegrationTest
  setup do
    @user = create(:user)
    @user.update!(state: 'active')
    @company = create(:company, user: @user)
    @employee = create(:employee, company: @company)
    @trip = create(:accommodation_schedule, employee: @employee, date: Date.new(2026, 12, 31))
    @mobile_client = Doorkeeper::Application.create!(name: 'テスト', confidential: false, redirect_uri: 'https://app.example.test/auth')
    @token = Doorkeeper::AccessToken.create!(application: @mobile_client, resource_owner_id: @user.id, scopes: 'travel:read',
                                             expires_in: 900)
    @headers = { 'Authorization' => "Bearer #{@token.plaintext_token}" }
  end

  test 'ログインCookieやクエリでは認証せず、期限切れトークンも拒否する' do
    post signin_path, params: { login: @user.login, password: 'password1234' }
    get '/api/v1/me'
    assert_response :unauthorized
    assert_match(/Bearer/, response.headers['WWW-Authenticate'])
    get '/api/v1/me', params: { access_token: @token.plaintext_token }
    assert_response :unauthorized
    @token.update_column(:created_at, 16.minutes.ago)
    api '/me', :unauthorized
  end

  test '権限外、期限切れ、無効化を区別する' do
    assert_equal({ 'id' => @user.id, 'expired' => false }, api('/me'))
    @user.update!(expires_at: Date.yesterday)
    assert_true api('/me')['expired']
    assert_equal 'expired', api('/companies', :forbidden)
    @token.update_column(:scopes, 'other')
    assert_equal 'insufficient_scope', api('/me', :forbidden)
    @user.update!(state: 'pending')
    assert_true @token.reload.revoked?
    api '/me', :unauthorized
  end

  test '会社と入力候補は本人に限定し、削除社員と不要な属性を返さない' do
    create(:company)
    create(:employee, company: @company).destroy!
    template = create(:expense_template, company: @company)
    template.update_column(:updated_at, Time.zone.local(2018, 6, 1))
    assert_equal [@company.slice(:id, :name)], api('/companies')
    options = api("/companies/#{@company.id}/options")
    assert_equal [@employee.slice(:id, :name)], options['employees']
    assert_equal [@trip.daily_allowance_id], options['daily_allowances'].pluck('id')
    assert_equal [@trip.accommodation_charge_id], options['accommodation_charges'].pluck('id')
    assert_true options['expense_templates'].first['needs_review']
  end

  test '一覧・詳細・月報で出発日と往復料金の扱いが一致する' do
    item = create(:trip_expense, schedule: @trip, price: 2200, round: true)
    create(:trip_expense, schedule: @trip, price: 300)
    create(:one_day_schedule, employee: @employee, date: @trip.date.tomorrow)
    row = api("/schedules?month=2026-12&employee_id=#{@employee.id}").fetch(0)
    assert_equal 12_500, row['total']
    assert_equal '2026-12-31', row['date']
    detail = api("/schedules/#{@trip.id}")
    assert_equal row, detail.except('trip_expenses')
    assert_equal item.id, detail['trip_expenses'].first['id']
    report = api("/employees/#{@employee.id}/monthly_report?month=2026-12")
    assert_equal 1, report['schedule_count']
    assert_equal 12_500, report['total']
    assert_equal 0, api("/employees/#{@employee.id}/monthly_report?month=2026-11")['total']
  end

  test '同日の出張はID降順でページ分割し月報は全件集計する' do
    20.times { create(:one_day_schedule, employee: @employee, date: @trip.date) }
    list = api('/schedules?month=2026-12')
    assert_equal 20, list.length
    assert_equal list.pluck('id').sort.reverse, list.pluck('id')
    assert_true response.parsed_body['meta']['has_next']
    assert_equal [@trip.id], api('/schedules?month=2026-12&page=2').pluck('id')
    assert_false response.parsed_body['meta']['has_next']
    assert_equal 21, api("/employees/#{@employee.id}/monthly_report?month=2026-12")['schedule_count']
  end

  test '他人と削除済み社員のデータは取得できない' do
    other = create(:schedule, date: @trip.date)
    api "/companies/#{other.employee.company_id}/options", :not_found
    @employee.destroy!
    [other, @trip].each do |trip|
      api "/schedules/#{trip.id}", :not_found
      api "/schedules?month=2026-12&employee_id=#{trip.employee_id}", :not_found
      api "/employees/#{trip.employee_id}/monthly_report?month=2026-12", :not_found
    end
    assert_empty api('/schedules?month=2026-12')
  end

  test '不正な月・ページ・IDを拒否する' do
    ['', '?month=2026-13', '?month=2026-12&page=0', '?month=2026-12&employee_id[]=1', '/12abc'].each do |suffix|
      assert_equal 'invalid_parameter', api("/schedules#{suffix}", :bad_request)
    end
  end

  private

  def api(path, status = :success)
    get "/api/v1#{path}", headers: @headers
    assert_response status
    assert_equal 'application/json', response.media_type
    assert_match(/no-store/, response.headers['Cache-Control'])
    return response.parsed_body.fetch('data') if status == :success

    response.parsed_body.fetch('errors').first.fetch('code')
  end
end
