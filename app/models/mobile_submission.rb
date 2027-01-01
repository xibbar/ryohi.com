class MobileSubmission < ActiveRecord::Base
  class Conflict < StandardError; end

  belongs_to :user
  scope :expired, -> { where(created_at: ..24.hours.ago) }

  def self.submit(user:, endpoint:, key:, body:)
    digest = Digest::SHA256.hexdigest(JSON.generate(canonical(body)))
    # Serialize writes for the same user, including concurrent retries before a
    # key exists. The response and all business records commit together.
    user.with_lock do
      requests = where(user_id: user.id)
      requests.expired.delete_all
      previous = requests.find_by(endpoint: endpoint, request_key: key)
      if previous
        user.schedules.find(previous.schedule_id)
        raise Conflict if digest != previous.body_digest

        previous.response_body
      else
        data = yield
        response = { data: data }.to_json
        requests.create!(endpoint: endpoint, request_key: key, body_digest: digest,
                         schedule_id: data.fetch('id'), response_body: response)
        response
      end
    end
  end

  def self.canonical(value)
    case value
    when Hash
      value.sort.to_h.transform_values { |item| canonical(item) }
    when Array
      value.map { |item| canonical(item) }
    else
      value
    end
  end
  private_class_method :canonical
end
