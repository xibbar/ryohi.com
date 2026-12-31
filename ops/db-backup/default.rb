# Run separately from host upgrades. Activation is a cutover step.
directory '/usr/local/libexec' do
  mode '0755'
end

remote_file '/usr/local/libexec/ryohi-db-backup' do
  source 'backup'
  owner 'root'
  group 'root'
  mode '0755'
end

%w[service timer].each do |kind|
  name = "ryohi-db-backup.#{kind}"
  remote_file "/etc/systemd/system/#{name}" do
    source name
    owner 'root'
    group 'root'
    mode '0644'
  end
end
