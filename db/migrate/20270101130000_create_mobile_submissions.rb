class CreateMobileSubmissions < ActiveRecord::Migration[8.1]
  def change
    create_table :mobile_submissions do |t|
      t.references :user, type: :integer, null: false, foreign_key: { on_delete: :cascade }
      t.string :endpoint, null: false
      t.uuid :request_key, null: false
      t.string :body_digest, null: false
      t.integer :schedule_id, null: false
      t.text :response_body, null: false
      t.datetime :created_at, null: false, index: true
      t.index [:user_id, :endpoint, :request_key], unique: true, name: 'unique_mobile_submission'
    end
  end
end
