require 'test_helper'

class IosTest < ActionDispatch::IntegrationTest
  test '関連ドメインは署名済みの旅費comとコールバックだけを指定する' do
    get '/.well-known/apple-app-site-association'
    assert_response :success
    assert_equal 'application/json', response.media_type
    app = '8422G67955.com.ryohi.mobile'
    assert_equal [app], response.parsed_body.dig('webcredentials', 'apps')
    assert_equal [{ 'appIDs' => [app], 'components' => [{ '/' => '/ios/callback' }] }],
                 response.parsed_body.dig('applinks', 'details')
  end

  test 'ブラウザに戻った場合は認可コードを表示しない' do
    get '/ios/callback', params: { code: 'sample_code', state: 'sample_state' }
    assert_response :success
    assert_includes response.headers['Cache-Control'], 'no-store'
    assert_equal 'no-referrer', response.headers['Referrer-Policy']
    assert_no_match(/sample_code|sample_state/, response.body)
  end
end
