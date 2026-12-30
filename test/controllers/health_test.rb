require 'test_helper'

class HealthTest < ActionDispatch::IntegrationTest
  test 'Kamal can check readiness without a session' do
    get '/up'
    assert_response :ok
    assert_equal 'ok', response.body
    assert_nil response.headers['Set-Cookie']
  end
end
