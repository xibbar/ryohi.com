class IosController < ActionController::API
  APP_ID = '8422G67955.com.ryohi.mobile'.freeze

  def association
    render json: {
      webcredentials: { apps: [APP_ID] },
      applinks: { details: [{ appIDs: [APP_ID], components: [{ '/' => '/ios/callback' }] }] }
    }
  end

  def callback
    response.headers['Cache-Control'] = 'no-store'
    response.headers['Referrer-Policy'] = 'no-referrer'
    render plain: 'アプリに戻れませんでした。旅費comアプリの設定からログインをやり直してください。'
  end
end
