namespace :mobile do
  desc 'Remove mobile submission responses older than 24 hours'
  task purge_submissions: :environment do
    MobileSubmission.expired.in_batches.delete_all
  end

  desc 'Register a public iOS client with a single HTTPS callback'
  task register: :environment do
    callback = ENV.fetch('MOBILE_REDIRECT_URI')
    uri = URI.parse(callback)
    abort 'Expected an HTTPS callback with a path' unless uri.is_a?(URI::HTTPS) && uri.host.present? &&
      uri.path.present? && !uri.userinfo && !uri.query && !uri.fragment && callback.bytesize <= 512

    client = Doorkeeper::Application.find_or_create_by!(redirect_uri: callback, confidential: false) do |app|
      app.name = '旅費com for iPhone'
      app.scopes = 'travel:read'
    end
    client.update!(scopes: 'travel:read travel:write') if ENV['MOBILE_WRITE'] == '1'
    puts "client_id=#{client.uid}"
  end
end
