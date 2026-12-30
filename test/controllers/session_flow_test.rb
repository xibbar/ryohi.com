require 'test_helper'

class SessionFlowTest < ActionDispatch::IntegrationTest
  test 'ログインフォームのCSRFトークンとCookieで旅費一覧を開ける' do
    user = create(:user)
    user.update!(state: "active")
    previous = ActionController::Base.allow_forgery_protection
    begin
      ActionController::Base.allow_forgery_protection = true
      get root_path
      assert_response :success
      token = css_select(%(form[action="#{signin_path}"] input[name="authenticity_token"])).first&.attr("value")
      assert token.present?
      post signin_path, params: { login: user.login, password: 'password1234', authenticity_token: token }
      assert_redirected_to schedules_path
      follow_redirect!
      assert_response :success
    ensure
      ActionController::Base.allow_forgery_protection = previous
    end
  end
end
