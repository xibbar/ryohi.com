ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)

require "bundler/setup"
ENV["PORT"] ||= "3030" if File.basename($PROGRAM_NAME) == "rails" && %w[server s].include?(ARGV.first)
