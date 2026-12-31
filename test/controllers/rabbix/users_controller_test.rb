require 'test_helper'

class Rabbix::UsersControllerTest < ActionController::TestCase
  test "user list requires basic authentication" do
    get :index
    assert_response :unauthorized
  end

  test "admin can render the user list with existing touch icons" do
    user = create(:user)
    original = Setting.values_at(:basic_name, :basic_pass)
    begin
      Setting.basic_name = "test-admin"
      Setting.basic_pass = "test-only"
      @request.headers["Authorization"] =
        ActionController::HttpAuthentication::Basic.encode_credentials("test-admin", "test-only")
      get :index
      assert_response :success
      assert_select "table td", text: user.login
      assert_select 'link[rel="apple-touch-icon-precomposed"]', count: 4 do |links|
        links.each do |link|
          filename = File.basename(link["href"]).sub(/-[0-9a-f]{32,}(?=\.png)/, "")
          assert Rails.root.join("app/assets/images", filename).file?, "Missing icon: #{filename}"
        end
      end
    ensure
      Setting.basic_name, Setting.basic_pass = original
    end
  end
end
