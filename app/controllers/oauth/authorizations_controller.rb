module Oauth
  class AuthorizationsController < Doorkeeper::AuthorizationsController
    layout false
    rate_limit to: 60, within: 1.minute, with: -> { head :too_many_requests }
    before_action :validate_mobile_request

    private

    def validate_mobile_request
      response.headers['Cache-Control'] = 'no-store'
      response.headers['Referrer-Policy'] = 'strict-origin'
      response.headers['Content-Security-Policy'] = "default-src 'none'; frame-ancestors 'none'; base-uri 'none'"
      @fields = params.slice(*pre_auth_param_fields).permit(:client_id, :redirect_uri, :response_type, :state, :scope,
                              :code_challenge, :code_challenge_method).to_h
      @client = Doorkeeper::Application.find_by(uid: @fields[:client_id], confidential: false)
      @scopes = @fields[:scope].to_s.split
      return render(:error, status: :bad_request) unless valid_fields?

      unless current_user&.active?
        return head :forbidden unless request.get? && !current_user

        session[:mobile_login] = { 'fields' => @fields, 'until' => 5.minutes.from_now.to_i }
        return redirect_to root_path
      end

      # Bind the displayed request to the account that actually gave consent.
      if request.get?
        session[:mobile_consent] = [current_user.id, @fields, 5.minutes.from_now.to_i]
      else
        user_id, fields, deadline = session.delete(:mobile_consent)
        head :forbidden unless user_id == current_user.id && fields == @fields && deadline > Time.current.to_i
      end
    end

    def valid_fields?
      @client && @client.redirect_uri.start_with?('https://') &&
        @client.redirect_uri == @fields[:redirect_uri] && @client.redirect_uri.bytesize <= 512 &&
        @fields[:response_type] == 'code' && @scopes.any? &&
        (@scopes - %w[travel:read travel:write]).empty? && (@scopes - @client.scopes.to_a).empty? &&
        @fields[:state].is_a?(String) && @fields[:state].present? && @fields[:state].bytesize <= 256 &&
        @fields[:code_challenge_method] == 'S256' &&
        /\A[A-Za-z0-9_-]{43}\z/.match?(@fields[:code_challenge]) &&
        !params.key?(:response_mode) && !params.key?(:resource)
    end
  end
end
