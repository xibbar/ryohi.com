require 'test_helper'

class MobileWriteTest < ActionDispatch::IntegrationTest
  setup do
    @user = create(:user)
    @user.update!(state: 'active')
    @company = create(:company, user: @user)
    @employee = create(:employee, company: @company)
    @rate = create(:daily_allowance, company: @company, one_day_allowance: 2500)
    @hotel = create(:accommodation_charge, company: @company)
    @client = Doorkeeper::Application.create!(name: '旅費テスト', confidential: false,
      scopes: 'travel:read travel:write', redirect_uri: 'https://app.example.test/callback')
    @token = issue(@user, 'travel:read travel:write')
    @key = SecureRandom.uuid
    @path = '/api/v1/schedules'
    @item = { section: '東京〜仙台', way: '新幹線', round: true, price: 22_400 }
    @body = { employee_id: @employee.id, daily_allowance_id: @rate.id, date: '2026-12-16',
              destination: '仙台', business: '打ち合わせ', days: 1, trip_expenses: [@item] }
  end

  test '一括登録と交通費追加の結果が参照APIとWeb月報に一致する' do
    trip = submit
    assert_equal 24_900, trip['total']
    assert_nil trip['accommodation_charge_id']
    @rate.update!(one_day_allowance: 9999)
    path = "#{@path}/#{trip['id']}"
    updated = submit(@item.merge(price: 500, round: false), path: "#{path}/trip_expenses")
    assert_equal [22_400, 500], updated['trip_expenses'].pluck('price')
    assert_equal 25_400, updated['total']
    assert_equal updated['total'], @employee.monthly_total(2026, 12)
    get path, headers: headers_for(@token)
    assert_response :success
    assert_equal updated, response.parsed_body['data']
    assert_equal trip, submit
    assert_equal 2, TripExpense.where(schedule_id: trip['id']).count
  end

  test '宿泊日当・帰着日・宿泊単価から合計を計算する' do
    trip = submit(@body.except(:trip_expenses).merge(days: 3, accommodation_charge_id: @hotel.id))
    assert_equal 7000, trip['daily_allowance_amount']
    assert_equal 10_000, trip['accommodation_charge_amount']
    assert_equal 17_000, trip['total']
    assert_empty trip['trip_expenses']
  end

  test '項目順の異なる再送も同一とみなし、内容の異なる再送は拒否する' do
    assert_difference('Schedule.count', 1) do
      first = submit
      assert_equal first, submit(@body.to_a.reverse.to_h.merge(trip_expenses: [@item.to_a.reverse.to_h]))
      submit(@body.merge(days: 2), status: 409)
      path = "#{@path}/#{first['id']}/trip_expenses"
      assert_difference('TripExpense.count', 1) do
        assert_equal submit(@item, path: path), submit(@item, path: path)
        submit(@item.merge(price: 1), path: path, status: 409)
      end
    end
  end

  test '明細途中のエラーで出張・先行明細・キーを取り消し同じキーで再試行できる' do
    assert_no_difference(['Schedule.count', 'TripExpense.count', 'MobileSubmission.count']) do
      error = submit(@body.merge(trip_expenses: [@item, @item.except(:way)]), status: 422)
      assert_equal 'trip_expenses[1].way', error['field']
      assert_equal 'required', error['code']
    end
    assert_difference('Schedule.count', 1) { submit }
  end

  test '明細上限・日数・日付・単価・未知の項目を検査する' do
    assert_no_difference('Schedule.count') do
      [{ days: 0 }, { days: 31, accommodation_charge_id: @hotel.id }, { days: '1' },
       { days: 2 }, { accommodation_charge_id: @hotel.id }, { date: '2026-02-29' },
       { destination: ' ' }, { total: 1 }, { user_id: @user.id }, { daily_allowance_amount: 2 },
       { trip_expenses: nil }, { trip_expenses: [@item] * 51 }, { trip_expenses: [nil] }].each do |fields|
        submit(@body.merge(fields), status: 422)
      end
    end
    assert_equal 50, submit(@body.merge(trip_expenses: [@item] * 50))['trip_expenses'].size
  end

  test '明細の金額・真偽値・文字列・所属IDの上書きを検査する' do
    path = "#{@path}/#{submit['id']}/trip_expenses"
    assert_no_difference('TripExpense.count') do
      [{ price: -1 }, { price: 2_147_483_648 }, { price: 1.5 }, { price: '100' },
       { round: 'false' }, { way: '' }, { schedule_id: 4 }].each do |fields|
        submit(@item.merge(fields), path: path, status: 422)
      end
    end
    assert_equal 24_900, submit(@item.merge(price: 0, round: false), path: path)['total']
  end

  test '認証・権限・利用期限は再送でも確認する' do
    submit
    submit(token: nil, status: 401)
    submit(token: issue(@user, 'travel:read'), status: 403)
    @user.update!(expires_at: Date.yesterday)
    submit(status: 403)
    @user.update!(expires_at: Date.current)
    @token.revoke
    submit(status: 401)
  end

  test 'ユーザー単位でキーを分離し、他人の出張や別会社の単価を拒否する' do
    other = create(:company, user: @user)
    stranger = create(:employee)
    stranger.company.user.update!(state: 'active')
    rate = create(:daily_allowance, company: stranger.company)
    submit(@body.merge(daily_allowance_id: create(:daily_allowance, company: other).id), status: 404)
    submit(@body.merge(days: 2, accommodation_charge_id: create(:accommodation_charge, company: other).id), status: 404)
    submit(@body.merge(employee_id: stranger.id), status: 404)
    trip = submit
    token = issue(stranger.company.user, 'travel:write')
    submit(@item, path: "#{@path}/#{trip['id']}/trip_expenses", token: token, status: 404)
    second = submit(@body.merge(employee_id: stranger.id, daily_allowance_id: rate.id), token: token)
    assert_not_equal trip['id'], second['id']
    @employee.destroy!
    submit(status: 404)
    submit(@item, path: "#{@path}/#{trip['id']}/trip_expenses", status: 404)
  end

  test 'キーとリクエスト形式を検査する' do
    submit(key: nil, status: 400)
    submit(key: 'invalid', status: 400)
    post @path, params: @body, headers: headers_for(@token)
    assert_response 415
    json_headers = headers_for(@token).merge('Content-Type' => 'application/json', 'Idempotency-Key' => @key)
    post @path, params: +'{"days":', headers: json_headers
    assert_response 400
    assert_equal 'invalid_json', response.parsed_body['errors'].first['code']
  end

  test '24時間経過したレコードは削除し別の登録には影響しない' do
    first = submit
    MobileSubmission.find_by!(request_key: @key).update_column(:created_at, 25.hours.ago)
    assert_not_equal first['id'], submit['id']
    assert_equal 1, MobileSubmission.where(user_id: @user.id).count
  end

  private

  def issue(user, scopes)
    Doorkeeper::AccessToken.create!(application: @client, resource_owner_id: user.id,
                                    scopes: scopes, expires_in: 900)
  end

  def headers_for(token)
    token ? { 'Authorization' => "Bearer #{token.plaintext_token}" } : {}
  end

  def submit(body = @body, path: @path, key: @key, token: @token, status: 201)
    headers = headers_for(token)
    headers['Idempotency-Key'] = key if key
    post path, params: body, headers: headers, as: :json
    assert_response status
    assert_match(/no-store/, response.headers['Cache-Control'])
    status == 201 ? response.parsed_body.fetch('data') : response.parsed_body.fetch('errors').first
  end
end
