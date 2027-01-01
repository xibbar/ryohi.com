module Oauth
  class TokensController < Doorkeeper::TokensController
    rate_limit to: 60, within: 1.minute, with: -> { render json: { error: 'slow_down' }, status: 429 }
    prepend_before_action :require_form_body

    def create
      rotating = params[:grant_type] == 'refresh_token'
      source = case params[:grant_type]
               when 'authorization_code'
                 return invalid_grant unless /\A[A-Za-z0-9._~-]{43,128}\z/.match?(params[:code_verifier])
                 Doorkeeper::AccessGrant.by_token(params[:code]) if params[:code].is_a?(String)
               when 'refresh_token'
                 Doorkeeper::AccessToken.by_refresh_token(params[:refresh_token]) if params[:refresh_token].is_a?(String)
               else
                 return render json: { error: 'unsupported_grant_type' }, status: :bad_request
               end
      return invalid_grant unless source && source.application.uid == params[:client_id]

      # Serialize exchanges with password changes and concurrent refreshes.
      User.transaction do
        user = User.lock.find_by(id: source.resource_owner_id)
        if !user&.active?
          invalid_grant
        elsif rotating && (source.reload.revoked? || source.created_at <= 30.days.ago)
          Doorkeeper::AccessToken.where(family_id: source.family_id, revoked_at: nil)
                                 .update_all(revoked_at: Time.current)
          invalid_grant
        else
          super
          if rotating && authorize_response.is_a?(Doorkeeper::OAuth::TokenResponse)
            authorize_response.token.update_column(:family_id, source.family_id)
          end
        end
      end
    end

    private

    def require_form_body
      response.headers['Cache-Control'] = 'no-store'
      return if request.query_string.empty? && request.media_type == 'application/x-www-form-urlencoded' &&
                request.request_parameters.values.all? { |value| value.is_a?(String) }

      render json: { error: 'invalid_request' }, status: :bad_request
    end

    def invalid_grant
      render json: { error: 'invalid_grant' }, status: :bad_request
    end
  end
end
