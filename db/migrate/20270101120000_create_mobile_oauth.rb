class CreateMobileOauth < ActiveRecord::Migration[8.1]
  def change
    create_table :oauth_applications do |t|
      t.string :name, null: false
      t.string :uid, null: false, index: { unique: true }
      t.string :secret
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: 'travel:read'
      t.boolean :confidential, null: false, default: false
      t.timestamps
    end

    create_table :oauth_access_tokens do |t|
      t.references :resource_owner, null: false, type: :integer, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :application, null: false, foreign_key: { to_table: :oauth_applications }
      t.string :token, null: false, index: { unique: true }
      t.string :refresh_token, index: { unique: true }
      # Each authorization starts a separate rotation chain. Deliberately omit
      # previous_refresh_token so Doorkeeper revokes the old pair immediately.
      t.uuid :family_id, null: false, default: -> { 'gen_random_uuid()' }, index: true
      t.integer :expires_in, null: false
      t.string :scopes, null: false
      t.datetime :created_at, null: false
      t.datetime :revoked_at
    end

    create_table :oauth_access_grants do |t|
      t.references :resource_owner, null: false, type: :integer, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :application, null: false, foreign_key: { to_table: :oauth_applications }
      t.references :access_token
      t.string :token, null: false, index: { unique: true }
      t.integer :expires_in, null: false
      t.text :redirect_uri, null: false
      t.string :scopes, null: false
      t.string :code_challenge, null: false
      t.string :code_challenge_method, null: false
      t.datetime :created_at, null: false
      t.datetime :revoked_at
    end
  end
end
