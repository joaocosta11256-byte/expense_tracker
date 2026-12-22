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

ActiveRecord::Schema[8.1].define(version: 2026_12_22_230000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "categories", force: :cascade do |t|
    t.decimal "budget_limit", precision: 10, scale: 2
    t.datetime "created_at", null: false
    t.string "kind"
    t.string "name"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.string "color"
    t.index ["user_id"], name: "index_categories_on_user_id"
  end

  create_table "categorization_rules", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "category_id", null: false
    t.string "pattern", null: false
    t.string "normalized_pattern", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_categorization_rules_on_category_id"
    t.index ["user_id", "normalized_pattern"], name: "index_categorization_rules_on_user_id_and_normalized_pattern", unique: true
    t.index ["user_id", "position"], name: "index_categorization_rules_on_user_id_and_position"
  end

  create_table "entries", force: :cascade do |t|
    t.decimal "amount"
    t.integer "category_id", null: false
    t.datetime "created_at", null: false
    t.date "date"
    t.string "description"
    t.datetime "updated_at", null: false
    t.integer "recurring_entry_id"
    t.date "recurring_on"
    t.string "import_key"
    t.integer "import_occurrence"
    t.index ["category_id"], name: "index_entries_on_category_id"
    t.index ["import_key", "import_occurrence"], name: "index_entries_on_import_key_and_import_occurrence", unique: true
    t.index ["recurring_entry_id", "recurring_on"], name: "index_entries_on_recurring_entry_id_and_recurring_on", unique: true
  end

  create_table "import_rows", force: :cascade do |t|
    t.integer "import_id", null: false
    t.integer "position", null: false
    t.text "cells", null: false
    t.integer "category_id"
    t.boolean "skipped", default: false, null: false
    t.text "correction"
    t.string "included_flag"
    t.index ["category_id"], name: "index_import_rows_on_category_id"
    t.index ["import_id", "position"], name: "index_import_rows_on_import_id_and_position", unique: true
  end

  create_table "imports", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "delimiter"
    t.integer "header_row", default: 0, null: false
    t.integer "row_count", default: 0, null: false
    t.text "headers"
    t.string "signature"
    t.string "number_format"
    t.integer "date_column"
    t.integer "description_column"
    t.integer "amount_column"
    t.integer "debit_column"
    t.integer "credit_column"
    t.datetime "mapped_at"
    t.datetime "purged_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "confirmed_at"
    t.integer "entries_count"
    t.index ["user_id", "signature", "mapped_at"], name: "index_imports_on_user_id_and_signature_and_mapped_at"
    t.index ["user_id"], name: "index_imports_on_user_id"
  end

  create_table "recovery_codes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "code_digest", null: false
    t.datetime "used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_recovery_codes_on_code_digest", unique: true
    t.index ["user_id"], name: "index_recovery_codes_on_user_id"
  end

  create_table "recurring_entries", force: :cascade do |t|
    t.integer "category_id", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.string "description", null: false
    t.string "frequency", null: false
    t.date "starts_on", null: false
    t.date "next_due_on", null: false
    t.date "last_posted_on"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active", "next_due_on"], name: "index_recurring_entries_on_active_and_next_due_on"
    t.index ["category_id"], name: "index_recurring_entries_on_category_id"
  end

  create_table "savings_contributions", force: :cascade do |t|
    t.integer "savings_goal_id", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.date "date", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["savings_goal_id"], name: "index_savings_contributions_on_savings_goal_id"
  end

  create_table "savings_goals", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.decimal "target_amount", precision: 10, scale: 2, null: false
    t.decimal "starting_amount", precision: 10, scale: 2, default: "0.0", null: false
    t.date "target_date"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_savings_goals_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_signed_in_at"
    t.string "otp_secret"
    t.integer "otp_last_used_at"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "categories", "users"
  add_foreign_key "categorization_rules", "categories"
  add_foreign_key "categorization_rules", "users"
  add_foreign_key "entries", "categories"
  add_foreign_key "entries", "recurring_entries", on_delete: :nullify
  add_foreign_key "import_rows", "categories", on_delete: :nullify
  add_foreign_key "import_rows", "imports", on_delete: :cascade
  add_foreign_key "imports", "users"
  add_foreign_key "recovery_codes", "users"
  add_foreign_key "recurring_entries", "categories"
  add_foreign_key "savings_contributions", "savings_goals"
  add_foreign_key "savings_goals", "users"
  add_foreign_key "sessions", "users"
end
