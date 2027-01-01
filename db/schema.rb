# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2027_01_01_130000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "accommodation_charges", id: :serial, force: :cascade do |t|
    t.integer "company_id"
    t.string "name"
    t.integer "amount"
    t.integer "position"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "bridges", id: :serial, force: :cascade do |t|
    t.integer "company_id"
    t.integer "position"
    t.integer "target_company_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "companies", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.integer "user_id"
  end

  create_table "daily_allowances", id: :serial, force: :cascade do |t|
    t.integer "company_id"
    t.string "name"
    t.integer "one_day_allowance"
    t.integer "accommodation_day_allowance"
    t.integer "return_day_allowance"
    t.integer "position"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "emails", id: :serial, force: :cascade do |t|
    t.integer "user_id"
    t.string "activate_key"
    t.string "email"
    t.datetime "deleted_at", precision: nil
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "employees", id: :serial, force: :cascade do |t|
    t.integer "company_id"
    t.string "name"
    t.datetime "deleted_at", precision: nil
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "expense_templates", id: :serial, force: :cascade do |t|
    t.integer "employee_id"
    t.integer "position"
    t.string "section"
    t.boolean "round", default: true, null: false
    t.string "way"
    t.integer "price"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.integer "company_id"
  end

  create_table "mobile_submissions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "endpoint", null: false
    t.uuid "request_key", null: false
    t.string "body_digest", null: false
    t.integer "schedule_id", null: false
    t.text "response_body", null: false
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_mobile_submissions_on_created_at"
    t.index ["user_id", "endpoint", "request_key"], name: "unique_mobile_submission", unique: true
    t.index ["user_id"], name: "index_mobile_submissions_on_user_id"
  end

  create_table "oauth_access_grants", force: :cascade do |t|
    t.integer "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.bigint "access_token_id"
    t.string "token", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", null: false
    t.string "code_challenge", null: false
    t.string "code_challenge_method", null: false
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.index ["access_token_id"], name: "index_oauth_access_grants_on_access_token_id"
    t.index ["application_id"], name: "index_oauth_access_grants_on_application_id"
    t.index ["resource_owner_id"], name: "index_oauth_access_grants_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_grants_on_token", unique: true
  end

  create_table "oauth_access_tokens", force: :cascade do |t|
    t.integer "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.string "refresh_token"
    t.uuid "family_id", default: -> { "gen_random_uuid()" }, null: false
    t.integer "expires_in", null: false
    t.string "scopes", null: false
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.index ["application_id"], name: "index_oauth_access_tokens_on_application_id"
    t.index ["family_id"], name: "index_oauth_access_tokens_on_family_id"
    t.index ["refresh_token"], name: "index_oauth_access_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_oauth_access_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_tokens_on_token", unique: true
  end

  create_table "oauth_applications", force: :cascade do |t|
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret"
    t.text "redirect_uri", null: false
    t.string "scopes", default: "travel:read", null: false
    t.boolean "confidential", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["uid"], name: "index_oauth_applications_on_uid", unique: true
  end

  create_table "passwords", id: :serial, force: :cascade do |t|
    t.integer "user_id"
    t.string "reset_key"
    t.datetime "deleted_at", precision: nil
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "schedules", id: :serial, force: :cascade do |t|
    t.integer "target_month_id"
    t.integer "trip_date"
    t.integer "days"
    t.string "destination"
    t.string "business"
    t.integer "daily_allowance_amount"
    t.integer "accommodation_charge_amount"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.date "date"
    t.integer "employee_id"
    t.integer "daily_allowance_id"
    t.integer "accommodation_charge_id"
  end

  create_table "target_months", id: :serial, force: :cascade do |t|
    t.integer "company_id"
    t.integer "employee_id"
    t.string "employee_name"
    t.integer "year"
    t.integer "month"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "trip_expenses", id: :serial, force: :cascade do |t|
    t.integer "schedule_id"
    t.string "section"
    t.boolean "round", default: true, null: false
    t.string "way"
    t.integer "price"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "users", id: :serial, force: :cascade do |t|
    t.string "login", null: false
    t.string "email"
    t.string "crypted_password"
    t.string "salt"
    t.string "name"
    t.string "state"
    t.string "activation_token"
    t.datetime "activation_token_expires_at", precision: nil
    t.string "reset_password_token"
    t.datetime "reset_password_token_expires_at", precision: nil
    t.datetime "reset_password_email_sent_at", precision: nil
    t.string "login_key"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.integer "staff_restrict", default: 5, null: false
    t.date "expires_at"
    t.string "prefecture"
    t.index ["activation_token"], name: "index_users_on_activation_token"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token"
  end

  add_foreign_key "mobile_submissions", "users", on_delete: :cascade
  add_foreign_key "oauth_access_grants", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_grants", "users", column: "resource_owner_id", on_delete: :cascade
  add_foreign_key "oauth_access_tokens", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_tokens", "users", column: "resource_owner_id", on_delete: :cascade
end
