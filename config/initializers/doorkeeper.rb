Doorkeeper.configure do
  orm :active_record
  base_controller 'ApplicationController'
  resource_owner_authenticator { current_user }
  grant_flows %w[authorization_code]
  client_authentication :none
  default_scopes :'travel:read'
  optional_scopes :'travel:write'
  enforce_configured_scopes
  force_pkce
  pkce_code_challenge_methods %w[S256]
  enforce_content_type
  access_token_methods :from_bearer_authorization
  authorization_code_expires_in 5.minutes
  access_token_expires_in 15.minutes
  use_refresh_token
  hash_token_secrets
  hash_application_secrets
end
