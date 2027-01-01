# Be sure to restart your server when you modify this file.

# Configure sensitive parameters which will be filtered from the log file.
Rails.application.config.filter_parameters += [:password, :token, :secret, :code, :state, :authorization, :redirect_uri]
Rails.application.config.filter_redirect += [/\bcode=/, /\bstate=/]
