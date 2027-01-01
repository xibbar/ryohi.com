module Api
  module V1
    class BaseController < ActionController::API
      class InvalidParameter < StandardError; end

      before_action :prevent_caching
      rate_limit to: 180, within: 1.minute, with: -> { failure(429, 'rate_limited', 'しばらく待って再試行してください') }
      before_action :authenticate_mobile
      before_action :require_subscription, except: :me

      rescue_from StandardError do |error|
        Rails.error.report(error, handled: true)
        failure(500, 'internal_error', '処理を完了できませんでした')
      end
      rescue_from ActiveRecord::RecordNotFound do
        failure(404, 'not_found', '対象が見つかりません')
      end
      rescue_from ActionDispatch::Http::Parameters::ParseError do
        failure(400, 'invalid_json', 'JSONを確認してください')
      end
      rescue_from InvalidParameter do |error|
        failure(400, 'invalid_parameter', '入力形式が正しくありません', error.message)
      end

      private

      def prevent_caching
        response.headers['Cache-Control'] = 'no-store'
      end

      def authenticate_mobile
        bearer = request.authorization.to_s[/\ABearer ([A-Za-z0-9._~+\/-]+=*)\z/i, 1]
        token = Doorkeeper::AccessToken.by_token(bearer) if bearer
        @user = User.find_by(id: token.resource_owner_id) if token&.accessible?
        unless @user&.active?
          response.headers['WWW-Authenticate'] = 'Bearer realm="ryohi"'
          return failure(401, 'unauthorized', '認証が必要です')
        end

        scope = request.post? ? 'travel:write' : 'travel:read'
        return if token.acceptable?([scope])

        response.headers['WWW-Authenticate'] = %(Bearer error="insufficient_scope", scope="#{scope}")
        failure(403, 'insufficient_scope', '必要な権限がありません')
      end

      def require_subscription
        failure(403, 'expired', '利用期限が切れています') if @user.expired?
      end

      def failure(status, code, message, field = nil)
        render json: { errors: [{ code: code, field: field, message: message }] }, status: status
      end
    end
  end
end
