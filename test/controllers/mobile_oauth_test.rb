require 'test_helper'

class MobileOauthTest < ActionDispatch::IntegrationTest
  setup do
    @user = create(:user)
    @user.update!(state: 'active')
    @client = Doorkeeper::Application.create!(name: '旅費テスト', confidential: false,
                                              redirect_uri: 'https://app.example.test/callback')
    @verifier = SecureRandom.urlsafe_base64(48)
    @fields = { client_id: @client.uid, redirect_uri: @client.redirect_uri, response_type: 'code',
                scope: 'travel:read', state: SecureRandom.hex(16), code_challenge_method: 'S256',
                code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(@verifier), padding: false) }
  end

  test 'iPhone連携のログインと許可はCSRF保護下で送信元とトークンを維持する' do
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    https!
    origin = { 'Origin' => 'https://www.example.com' }
    get '/oauth/authorize', params: @fields
    follow_redirect!
    assert_equal 'strict-origin', response.headers['Referrer-Policy']
    token = css_select('form input[name="authenticity_token"]').first['value']
    post signin_path, params: { login: @user.login, password: 'password1234', authenticity_token: token }, headers: origin
    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_equal 'strict-origin', response.headers['Referrer-Policy']
    token = css_select('form input[name="authenticity_token"]').first['value']
    post '/oauth/authorize', params: @fields.merge(authenticity_token: token), headers: origin
    assert callback.fetch('code').present?
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  test 'Webログイン後に同意しコードを一度だけ交換できる' do
    get '/oauth/authorize', params: @fields
    assert_redirected_to root_path
    follow_redirect!
    assert_response :success
    assert_select 'form[action="/"] input[autocomplete="username"]'
    assert_select 'input[autocomplete="current-password"]'
    assert_select 'script', count: 0
    sign_in
    follow_redirect!
    assert_response :success
    assert_select 'form', count: 2
    code = consent
    pair = exchange(code)
    assert_equal 'travel:read', pair['scope']
    assert_equal 900, pair['expires_in']
    assert_not_equal code, Doorkeeper::AccessGrant.by_token(code).token
    token = Doorkeeper::AccessToken.by_token(pair['access_token'])
    assert_not_equal pair['access_token'], token.token
    assert_not_equal pair['refresh_token'], token.refresh_token
    get '/api/v1/me', headers: { 'Authorization' => "Bearer #{pair['access_token']}" }
    assert_response :success
    assert_equal @user.id, response.parsed_body['data']['id']
    exchange(code, status: :bad_request)
  end

  test '不正な認可要求を拒否し、利用者が拒否した場合はコードを発行しない' do
    sign_in
    [{ redirect_uri: 'https://other.example.test/' }, { scope: 'travel:write' },
     { state: '' }, { code_challenge_method: 'plain' }, { code_challenge: '' }].each do |changes|
      get '/oauth/authorize', params: @fields.merge(changes)
      assert_response :bad_request
    end
    get '/oauth/authorize', params: @fields
    assert_no_difference('Doorkeeper::AccessGrant.count') do
      delete '/oauth/authorize', params: @fields
      assert_equal 'access_denied', callback['error']
    end
  end

  test '承認した内容の差し替えと異なるverifierを拒否する' do
    sign_in
    get '/oauth/authorize', params: @fields
    post '/oauth/authorize', params: @fields.merge(state: 'changed')
    assert_response :forbidden
    get '/oauth/authorize', params: @fields
    exchange(consent, verifier: 'a' * 64, status: :bad_request)
  end

  test '更新時に旧ペアを失効させ、再利用時は同じ系列だけ失効させる' do
    sign_in
    first = issue
    other = issue
    current = refresh(first)
    assert_not_equal current['refresh_token'], first['refresh_token']
    assert_false active?(first)
    assert_true active?(current)
    refresh(first, status: :bad_request)
    assert_false active?(current)
    assert_true active?(other)
    post '/oauth/revoke', params: { client_id: @client.uid, token: other['refresh_token'] }
    assert_response :success
    assert_false active?(other)
  end

  test '利用者のパスワード変更時はコードとすべての端末を失効させる' do
    sign_in
    pair = issue
    get '/oauth/authorize', params: @fields
    code = consent
    @user.update!(password: 'newpass1234', password_confirmation: 'newpass1234')
    assert_false active?(pair)
    exchange(code, status: :bad_request)
    refresh(pair, status: :bad_request)
  end

  test '更新期限を過ぎると再ログインが必要になる' do
    sign_in
    pair = issue
    Doorkeeper::AccessToken.by_token(pair['access_token']).update_column(:created_at, 31.days.ago)
    refresh(pair, status: :bad_request)
  end

  test 'CSRF保護を有効にしてWebのログインと同意フォームを送信できる' do
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    get '/oauth/authorize', params: @fields
    follow_redirect!
    token = css_select('form[action="/"] input[name="authenticity_token"]').first['value']
    post signin_path, params: { login: @user.login, password: 'password1234', authenticity_token: token }
    follow_redirect!
    assert_response :success
    form = css_select('form[action="/oauth/authorize"]').first
    fields = form.css('input[type="hidden"]').to_h { |input| [input['name'], input['value']] }
    assert_not_nil fields['authenticity_token']
    post '/oauth/authorize', params: fields
    assert_not_nil callback['code']
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  test '認可コード期限とトークン送信方法を検証する' do
    sign_in
    get '/oauth/authorize', params: @fields
    code = consent
    Doorkeeper::AccessGrant.by_token(code).update_column(:created_at, 6.minutes.ago)
    exchange(code, status: :bad_request)
    post '/oauth/token?code=invalid', params: { grant_type: 'authorization_code' }
    assert_response :bad_request
    post '/oauth/token', params: { grant_type: 'password' }
    assert_response :bad_request
    post '/oauth/token', params: { grant_type: 'refresh_token' }, as: :json
    assert_response :bad_request
  end

  test '古いアクセストークンの失効と更新の有効期間は独立する' do
    sign_in
    pair = issue
    Doorkeeper::AccessToken.by_token(pair['access_token']).update_column(:created_at, 1.day.ago)
    assert_false active?(pair)
    updated = refresh(pair)
    assert_true active?(updated)
    post '/oauth/revoke', params: { client_id: @client.uid, token: updated['access_token'] }
    assert_response :success
    assert_false active?(updated)
    refresh(updated, status: :bad_request)
  end

  test '登録にはクライアントの許可と本人の同意が必要で既存の権限は変わらない' do
    sign_in
    read_only = issue
    @fields[:scope] = 'travel:read travel:write'
    get '/oauth/authorize', params: @fields
    assert_response :bad_request
    @client.update!(scopes: @fields[:scope])
    get '/oauth/authorize', params: @fields
    assert_response :success
    assert_select 'input[type=submit][value=?]', '登録と閲覧を許可する'
    pair = exchange(consent)
    assert_equal @fields[:scope], pair.fetch('scope')
    assert_equal 'travel:read', refresh(read_only)['scope']
    employee = create(:employee, company: create(:company, user: @user))
    rate = create(:daily_allowance, company: employee.company)
    post '/api/v1/schedules', as: :json,
         headers: { 'Authorization' => "Bearer #{pair['access_token']}", 'Idempotency-Key' => SecureRandom.uuid },
         params: { date: '2026-12-01', days: 1, business: '訪問', destination: '東京',
                   employee_id: employee.id, daily_allowance_id: rate.id }
    assert_response :created
  end

  private

  def sign_in
    post signin_path, params: { login: @user.login, password: 'password1234' }
    assert_response :redirect
  end

  def callback
    assert_response :redirect
    uri = URI.parse(response.location)
    assert_equal @client.redirect_uri, response.location.split('?').first
    query = Rack::Utils.parse_query(uri.query)
    assert_equal @fields[:state], query['state']
    query
  end

  def consent
    post '/oauth/authorize', params: @fields
    callback.fetch('code')
  end

  def issue
    get '/oauth/authorize', params: @fields
    assert_response :success
    exchange(consent)
  end

  def exchange(code, verifier: @verifier, status: :success)
    post '/oauth/token', params: { client_id: @client.uid, grant_type: 'authorization_code',
                                  code: code, redirect_uri: @client.redirect_uri, code_verifier: verifier }
    assert_response status
    response.parsed_body
  end

  def refresh(pair, status: :success)
    post '/oauth/token', params: { client_id: @client.uid, grant_type: 'refresh_token',
                                  refresh_token: pair.fetch('refresh_token') }
    assert_response status
    response.parsed_body
  end

  def active?(pair)
    Doorkeeper::AccessToken.by_token(pair.fetch('access_token')).accessible?
  end
end
