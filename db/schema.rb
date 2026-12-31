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

ActiveRecord::Schema[8.0].define(version: 2026_12_30_200000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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

  create_table "ahoy_events", force: :cascade do |t|
    t.bigint "visit_id"
    t.bigint "user_id"
    t.string "name"
    t.jsonb "properties"
    t.datetime "time"
    t.index ["name", "time"], name: "index_ahoy_events_on_name_and_time"
    t.index ["properties"], name: "index_ahoy_events_on_properties", opclass: :jsonb_path_ops, using: :gin
    t.index ["user_id"], name: "index_ahoy_events_on_user_id"
    t.index ["visit_id"], name: "index_ahoy_events_on_visit_id"
  end

  create_table "ahoy_visits", force: :cascade do |t|
    t.string "visit_token"
    t.string "visitor_token"
    t.bigint "user_id"
    t.string "ip"
    t.text "user_agent"
    t.text "referrer"
    t.string "referring_domain"
    t.text "landing_page"
    t.string "browser"
    t.string "os"
    t.string "device_type"
    t.string "country"
    t.string "region"
    t.string "city"
    t.float "latitude"
    t.float "longitude"
    t.string "utm_source"
    t.string "utm_medium"
    t.string "utm_term"
    t.string "utm_content"
    t.string "utm_campaign"
    t.string "app_version"
    t.string "os_version"
    t.string "platform"
    t.datetime "started_at"
    t.index ["user_id"], name: "index_ahoy_visits_on_user_id"
    t.index ["visit_token"], name: "index_ahoy_visits_on_visit_token", unique: true
    t.index ["visitor_token"], name: "index_ahoy_visits_on_visitor_token"
  end

  create_table "asaas_webhook_logs", force: :cascade do |t|
    t.string "event_type", null: false
    t.string "asaas_payment_id"
    t.jsonb "payload", null: false
    t.integer "status", default: 0
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asaas_payment_id"], name: "index_asaas_webhook_logs_on_asaas_payment_id"
    t.index ["created_at"], name: "index_asaas_webhook_logs_on_created_at"
    t.index ["event_type"], name: "index_asaas_webhook_logs_on_event_type"
  end

  create_table "audits", force: :cascade do |t|
    t.bigint "auditable_id"
    t.string "auditable_type"
    t.bigint "associated_id"
    t.string "associated_type"
    t.bigint "user_id"
    t.string "user_type"
    t.string "username"
    t.string "action"
    t.jsonb "audited_changes"
    t.integer "version", default: 0
    t.string "comment"
    t.string "remote_address"
    t.string "request_uuid"
    t.datetime "created_at"
    t.index ["associated_type", "associated_id"], name: "associated_index"
    t.index ["auditable_type", "auditable_id", "version"], name: "auditable_index"
    t.index ["created_at"], name: "index_audits_on_created_at"
    t.index ["request_uuid"], name: "index_audits_on_request_uuid"
    t.index ["user_id", "user_type"], name: "user_index"
  end

  create_table "billing_tiers", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.decimal "min_revenue", precision: 14, scale: 2, null: false
    t.decimal "max_revenue", precision: 14, scale: 2
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.string "color", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_billing_tiers_on_key", unique: true
    t.index ["position"], name: "index_billing_tiers_on_position", unique: true
  end

  create_table "cash_register_transactions", force: :cascade do |t|
    t.bigint "cash_register_id", null: false
    t.integer "kind"
    t.decimal "amount"
    t.string "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cash_register_id"], name: "index_cash_register_transactions_on_cash_register_id"
  end

  create_table "cash_registers", force: :cascade do |t|
    t.datetime "opened_at"
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "shop_id", null: false
    t.index ["shop_id"], name: "index_cash_registers_on_shop_id"
  end

  create_table "catalog_categories", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "priority", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "sunday_active", default: true, null: false
    t.boolean "monday_active", default: true, null: false
    t.boolean "tuesday_active", default: true, null: false
    t.boolean "wednesday_active", default: true, null: false
    t.boolean "thursday_active", default: true, null: false
    t.boolean "friday_active", default: true, null: false
    t.boolean "saturday_active", default: true, null: false
    t.index ["shop_id", "name"], name: "index_catalog_categories_on_shop_id_and_name", unique: true
    t.index ["shop_id"], name: "index_catalog_categories_on_shop_id"
  end

  create_table "catalog_complement_groups", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "shop_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_id"], name: "index_catalog_complement_groups_on_shop_id"
  end

  create_table "catalog_complement_options", force: :cascade do |t|
    t.string "name", null: false
    t.decimal "price", precision: 10, scale: 2, default: "0.0"
    t.bigint "catalog_complement_group_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", default: 0, null: false
    t.index ["catalog_complement_group_id", "position"], name: "idx_on_catalog_complement_group_id_position_6ee5da5343"
    t.index ["catalog_complement_group_id"], name: "idx_on_catalog_complement_group_id_7dc4f50721"
  end

  create_table "catalog_groups", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.integer "priority", default: 0
    t.bigint "shop_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "active", default: true, null: false
    t.bigint "catalog_category_id"
    t.index ["catalog_category_id", "priority"], name: "index_catalog_groups_on_catalog_category_id_and_priority"
    t.index ["catalog_category_id"], name: "index_catalog_groups_on_catalog_category_id"
    t.index ["shop_id"], name: "index_catalog_groups_on_shop_id"
  end

  create_table "catalog_item_extras", force: :cascade do |t|
    t.string "name", null: false
    t.decimal "price", precision: 10, scale: 2, null: false
    t.bigint "catalog_item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_id"], name: "index_catalog_item_extras_on_catalog_item_id"
  end

  create_table "catalog_item_prepare_methods", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "catalog_item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_id"], name: "index_catalog_item_prepare_methods_on_catalog_item_id"
  end

  create_table "catalog_item_step_options", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "catalog_item_step_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "price", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "position", default: 0, null: false
    t.text "description"
    t.boolean "active", default: true, null: false
    t.index ["catalog_item_step_id", "position"], name: "idx_on_catalog_item_step_id_position_9e29a7fb9d"
    t.index ["catalog_item_step_id"], name: "index_catalog_item_step_options_on_catalog_item_step_id"
  end

  create_table "catalog_item_steps", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "catalog_item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "required", default: true, null: false
    t.integer "position", default: 0, null: false
    t.string "print_label"
    t.text "description"
    t.boolean "include_in_print", default: true, null: false
    t.index ["catalog_item_id", "position"], name: "index_catalog_item_steps_on_catalog_item_id_and_position"
    t.index ["catalog_item_id"], name: "index_catalog_item_steps_on_catalog_item_id"
  end

  create_table "catalog_items", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.integer "item_type", null: false
    t.float "price"
    t.float "price_with_discount"
    t.float "measure_interval"
    t.float "min_weight"
    t.float "max_weight"
    t.integer "priority", default: 0
    t.bigint "catalog_group_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "cost", precision: 10, scale: 2
    t.string "ncm_code"
    t.boolean "highlight", default: false, null: false
    t.boolean "sunday_active", default: true, null: false
    t.boolean "monday_active", default: true, null: false
    t.boolean "tuesday_active", default: true, null: false
    t.boolean "wednesday_active", default: true, null: false
    t.boolean "thursday_active", default: true, null: false
    t.boolean "friday_active", default: true, null: false
    t.boolean "saturday_active", default: true, null: false
    t.boolean "promotion_tag", default: false, null: false
    t.boolean "best_seller_tag", default: false, null: false
    t.boolean "new_tag", default: false, null: false
    t.boolean "available_delivery", default: true, null: false
    t.boolean "available_dine_in", default: true, null: false
    t.boolean "active", default: true, null: false
    t.integer "prepare_methods_limit"
    t.string "assembly_pricing_mode", default: "sum", null: false
    t.string "barcode"
    t.integer "scale_code"
    t.boolean "available_catalog", default: true, null: false
    t.boolean "available_pdv", default: true, null: false
    t.boolean "shared_code", default: false, null: false
    t.boolean "free_delivery_enabled", default: false, null: false
    t.integer "free_delivery_scope", default: 0, null: false
    t.decimal "free_delivery_max_distance_km", precision: 6, scale: 2
    t.string "assembly_print_label"
    t.string "prepare_print_label"
    t.string "extras_print_label"
    t.string "print_name"
    t.bigint "shop_id", null: false
    t.boolean "step_images_enabled", default: false, null: false
    t.index ["available_delivery"], name: "index_catalog_items_on_available_delivery"
    t.index ["available_dine_in"], name: "index_catalog_items_on_available_dine_in"
    t.index ["best_seller_tag"], name: "index_catalog_items_on_best_seller_tag"
    t.index ["catalog_group_id"], name: "index_catalog_items_on_catalog_group_id"
    t.index ["highlight"], name: "index_catalog_items_on_highlight"
    t.index ["new_tag"], name: "index_catalog_items_on_new_tag"
    t.index ["promotion_tag"], name: "index_catalog_items_on_promotion_tag"
    t.index ["shop_id"], name: "index_catalog_items_on_shop_id"
  end

  create_table "catalog_items_complement_groups", force: :cascade do |t|
    t.bigint "catalog_item_id", null: false
    t.bigint "catalog_complement_group_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_complement_group_id"], name: "idx_on_catalog_complement_group_id_89dea260b6"
    t.index ["catalog_item_id"], name: "index_catalog_items_complement_groups_on_catalog_item_id"
  end

  create_table "catalog_items_free_delivery_neighborhoods", force: :cascade do |t|
    t.bigint "catalog_item_id", null: false
    t.bigint "shop_delivery_neighborhood_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_id", "shop_delivery_neighborhood_id"], name: "index_catalog_items_free_delivery_neighborhoods_unique", unique: true
    t.index ["catalog_item_id"], name: "index_item_free_delivery_neighborhoods_on_item_id"
    t.index ["shop_delivery_neighborhood_id"], name: "index_item_free_delivery_neighborhoods_on_neighborhood_id"
  end

  create_table "catalog_items_ingredients", force: :cascade do |t|
    t.bigint "catalog_item_id", null: false
    t.bigint "ingredient_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_id", "ingredient_id"], name: "idx_catalog_items_ingredients_unique", unique: true
    t.index ["catalog_item_id"], name: "index_catalog_items_ingredients_on_catalog_item_id"
    t.index ["ingredient_id"], name: "index_catalog_items_ingredients_on_ingredient_id"
  end

  create_table "commission_payouts", force: :cascade do |t|
    t.bigint "shop_id"
    t.decimal "total_amount", precision: 10, scale: 2, null: false
    t.integer "status", default: 0, null: false
    t.datetime "paid_at"
    t.text "notes"
    t.string "receipt_url"
    t.string "pix_key"
    t.string "document"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "group_id", null: false
    t.index ["group_id"], name: "index_commission_payouts_on_group_id"
    t.index ["shop_id"], name: "index_commission_payouts_on_shop_id"
    t.index ["status"], name: "index_commission_payouts_on_status"
  end

  create_table "commissions", force: :cascade do |t|
    t.bigint "referrer_shop_id"
    t.bigint "referred_shop_id"
    t.bigint "monthly_charge_id", null: false
    t.bigint "commission_payout_id"
    t.integer "reference_month", null: false
    t.integer "reference_year", null: false
    t.decimal "base_amount", precision: 10, scale: 2, null: false
    t.decimal "rate", precision: 5, scale: 2, null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.integer "status", default: 0, null: false
    t.date "available_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "referrer_group_id", null: false
    t.bigint "referred_group_id", null: false
    t.index ["commission_payout_id"], name: "index_commissions_on_commission_payout_id"
    t.index ["monthly_charge_id"], name: "index_commissions_on_monthly_charge_id", unique: true
    t.index ["referred_group_id"], name: "index_commissions_on_referred_group_id"
    t.index ["referred_shop_id"], name: "index_commissions_on_referred_shop_id"
    t.index ["referrer_group_id", "status"], name: "index_commissions_on_referrer_group_id_and_status"
    t.index ["referrer_group_id"], name: "index_commissions_on_referrer_group_id"
    t.index ["referrer_shop_id", "status"], name: "index_commissions_on_referrer_shop_id_and_status"
    t.index ["referrer_shop_id"], name: "index_commissions_on_referrer_shop_id"
  end

  create_table "coupons", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.string "code", null: false
    t.integer "discount_type", default: 0, null: false
    t.decimal "value", precision: 10, scale: 2, null: false
    t.decimal "minimum_order_value", precision: 10, scale: 2, default: "0.0"
    t.integer "usage_limit"
    t.integer "usage_count", default: 0, null: false
    t.datetime "starts_at"
    t.datetime "expires_at"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_id", "code"], name: "index_coupons_on_shop_id_and_code", unique: true
    t.index ["shop_id"], name: "index_coupons_on_shop_id"
  end

  create_table "customer_addresses", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.bigint "shop_id"
    t.string "address", null: false
    t.string "number"
    t.string "neighborhood"
    t.bigint "shop_delivery_neighborhood_id"
    t.string "complement"
    t.string "reference"
    t.decimal "latitude", precision: 10, scale: 7
    t.decimal "longitude", precision: 10, scale: 7
    t.boolean "is_default", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "group_id", null: false
    t.index ["customer_id", "group_id"], name: "index_customer_addresses_one_default_per_group", unique: true, where: "is_default"
    t.index ["customer_id"], name: "index_customer_addresses_on_customer_id"
    t.index ["group_id"], name: "index_customer_addresses_on_group_id"
    t.index ["shop_delivery_neighborhood_id"], name: "index_customer_addresses_on_shop_delivery_neighborhood_id"
    t.index ["shop_id"], name: "index_customer_addresses_on_shop_id"
  end

  create_table "customers", force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.string "cellphone"
    t.string "password_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "blocked", default: false, null: false
    t.bigint "created_by_shop_id"
    t.bigint "group_id", null: false
    t.index "group_id, lower(btrim((email)::text))", name: "index_customers_on_group_id_and_normalized_email", unique: true, where: "((email IS NOT NULL) AND (btrim((email)::text) <> ''::text))"
    t.index ["created_by_shop_id"], name: "index_customers_on_created_by_shop_id"
    t.index ["group_id", "cellphone"], name: "index_customers_on_group_id_and_cellphone", unique: true, where: "((cellphone IS NOT NULL) AND (btrim((cellphone)::text) <> ''::text))"
    t.index ["group_id"], name: "index_customers_on_group_id"
  end

  create_table "friendly_id_slugs", force: :cascade do |t|
    t.string "slug", null: false
    t.integer "sluggable_id", null: false
    t.string "sluggable_type", limit: 50
    t.string "scope"
    t.datetime "created_at"
    t.index ["slug", "sluggable_type", "scope"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type_and_scope", unique: true
    t.index ["slug", "sluggable_type"], name: "index_friendly_id_slugs_on_slug_and_sluggable_type"
    t.index ["sluggable_type", "sluggable_id"], name: "index_friendly_id_slugs_on_sluggable_type_and_sluggable_id"
  end

  create_table "group_memberships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "group_id", null: false
    t.integer "role", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_group_memberships_on_group_id"
    t.index ["user_id", "group_id"], name: "index_group_memberships_on_user_id_and_group_id", unique: true
    t.index ["user_id"], name: "index_group_memberships_on_user_id"
  end

  create_table "ingredients", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.string "name", null: false
    t.boolean "in_stock", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_id", "name"], name: "index_ingredients_on_shop_id_and_name", unique: true
    t.index ["shop_id"], name: "index_ingredients_on_shop_id"
  end

  create_table "monthly_charges", force: :cascade do |t|
    t.bigint "shop_id"
    t.integer "reference_month", null: false
    t.integer "reference_year", null: false
    t.decimal "monthly_revenue", precision: 10, scale: 2, null: false
    t.decimal "charge_amount", precision: 10, scale: 2, null: false
    t.integer "billing_tier", null: false
    t.integer "status", default: 0, null: false
    t.date "due_date", null: false
    t.datetime "paid_at"
    t.string "asaas_payment_id"
    t.string "asaas_invoice_url"
    t.text "asaas_pix_code"
    t.string "asaas_boleto_url"
    t.text "cancellation_reason"
    t.datetime "cancelled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "group_id", null: false
    t.index ["due_date"], name: "index_monthly_charges_on_due_date"
    t.index ["group_id", "reference_year", "reference_month"], name: "idx_charges_group_period", unique: true
    t.index ["group_id"], name: "index_monthly_charges_on_group_id"
    t.index ["shop_id"], name: "index_monthly_charges_on_shop_id"
    t.index ["status"], name: "index_monthly_charges_on_status"
  end

  create_table "order_addresses", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "address"
    t.string "neighborhood"
    t.bigint "shop_delivery_neighborhood_id"
    t.string "complement"
    t.string "reference"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "latitude", precision: 10, scale: 7
    t.decimal "longitude", precision: 10, scale: 7
    t.decimal "distance_km", precision: 6, scale: 2
    t.decimal "store_latitude", precision: 10, scale: 7
    t.decimal "store_longitude", precision: 10, scale: 7
    t.integer "duration_minutes"
    t.integer "delivery_fee_kind"
    t.string "number"
    t.index ["order_id"], name: "index_order_addresses_on_order_id"
    t.index ["shop_delivery_neighborhood_id"], name: "index_order_addresses_on_shop_delivery_neighborhood_id"
  end

  create_table "order_item_complements", force: :cascade do |t|
    t.bigint "order_item_id", null: false
    t.bigint "catalog_complement_option_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_complement_option_id"], name: "index_order_item_complements_on_catalog_complement_option_id"
    t.index ["order_item_id"], name: "index_order_item_complements_on_order_item_id"
  end

  create_table "order_item_extras", force: :cascade do |t|
    t.bigint "order_item_id", null: false
    t.bigint "catalog_item_extra_id"
    t.string "name", null: false
    t.decimal "price", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_extra_id"], name: "index_order_item_extras_on_catalog_item_extra_id"
    t.index ["order_item_id"], name: "index_order_item_extras_on_order_item_id"
  end

  create_table "order_item_prepare_methods", force: :cascade do |t|
    t.string "name"
    t.bigint "catalog_item_prepare_method_id"
    t.bigint "order_item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_prepare_method_id"], name: "idx_on_catalog_item_prepare_method_id_ae92b42277"
    t.index ["order_item_id"], name: "index_order_item_prepare_methods_on_order_item_id"
  end

  create_table "order_item_steps", force: :cascade do |t|
    t.bigint "order_item_id", null: false
    t.bigint "catalog_item_step_id"
    t.bigint "catalog_item_step_option_id"
    t.string "name"
    t.string "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "price", precision: 10, scale: 2, default: "0.0", null: false
    t.boolean "include_in_print", default: true, null: false
    t.index ["catalog_item_step_id"], name: "index_order_item_steps_on_catalog_item_step_id"
    t.index ["catalog_item_step_option_id"], name: "index_order_item_steps_on_catalog_item_step_option_id"
    t.index ["order_item_id"], name: "index_order_item_steps_on_order_item_id"
  end

  create_table "order_items", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.text "observation"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "catalog_item_id"
    t.decimal "price", precision: 10, scale: 2
    t.decimal "price_with_discount", precision: 10, scale: 2
    t.integer "quantity"
    t.integer "item_type"
    t.string "name"
    t.decimal "total_price", precision: 10, scale: 2
    t.decimal "weight", precision: 10, scale: 3
    t.boolean "weight_confirmed", default: false, null: false
    t.boolean "weight_total", default: false, null: false
    t.string "print_name"
    t.decimal "requested_weight", precision: 10, scale: 3
    t.boolean "requested_weight_total", default: false, null: false
    t.index ["catalog_item_id"], name: "index_order_items_on_catalog_item_id"
    t.index ["order_id"], name: "index_order_items_on_order_id"
  end

  create_table "order_payments", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.integer "payment_method", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.bigint "cash_register_transaction_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "adjustment_amount", precision: 10, scale: 2, default: "0.0", null: false
    t.index ["cash_register_transaction_id"], name: "index_order_payments_on_cash_register_transaction_id"
    t.index ["order_id"], name: "index_order_payments_on_order_id"
  end

  create_table "order_reviews", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.bigint "shop_id", null: false
    t.bigint "customer_id"
    t.integer "rating", null: false
    t.text "comment"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_order_reviews_on_customer_id"
    t.index ["order_id"], name: "index_order_reviews_on_order_id", unique: true
    t.index ["shop_id", "rating"], name: "index_order_reviews_on_shop_id_and_rating"
    t.index ["shop_id"], name: "index_order_reviews_on_shop_id"
  end

  create_table "orders", force: :cascade do |t|
    t.bigint "customer_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "status", default: 0
    t.decimal "total_price", precision: 10, scale: 2
    t.boolean "withdrawal", default: false
    t.datetime "deleted_at"
    t.bigint "shop_id", null: false
    t.integer "payment_method", default: 0
    t.decimal "delivery_fee", precision: 10, scale: 2
    t.decimal "total_items_price", precision: 10, scale: 2
    t.datetime "paid_at"
    t.string "delivery_person"
    t.integer "cancellation_reason_type", default: 0
    t.bigint "cash_register_transaction_id"
    t.string "customer_name"
    t.string "customer_phone"
    t.text "cancellation_reason"
    t.datetime "left_for_delivery_at"
    t.datetime "delivered_at"
    t.integer "kind"
    t.bigint "coupon_id"
    t.decimal "discount_amount", precision: 10, scale: 2, default: "0.0"
    t.decimal "payment_adjustment_amount", precision: 10, scale: 2, default: "0.0", null: false
    t.bigint "table_session_id"
    t.datetime "accepted_at"
    t.datetime "ready_at"
    t.bigint "created_by_user_id"
    t.string "review_token"
    t.decimal "manual_adjustment", precision: 10, scale: 2, default: "0.0"
    t.string "asaas_payment_id"
    t.text "asaas_pix_code"
    t.datetime "asaas_pix_expires_at"
    t.bigint "delivery_person_user_id"
    t.integer "manual_pix_payment_moment"
    t.decimal "pickup_adjustment_amount", precision: 10, scale: 2, default: "0.0", null: false
    t.text "observation"
    t.datetime "scheduled_for"
    t.datetime "scheduled_confirmed_at"
    t.datetime "scheduled_released_at"
    t.string "scheduled_job_id"
    t.datetime "cancelled_at"
    t.bigint "cancelled_by_user_id"
    t.decimal "change_for", precision: 10, scale: 2
    t.string "public_token", default: -> { "replace((gen_random_uuid())::text, '-'::text, ''::text)" }
    t.text "delivery_observation"
    t.bigint "group_id", null: false
    t.index ["asaas_payment_id"], name: "index_orders_on_asaas_payment_id", unique: true, where: "(asaas_payment_id IS NOT NULL)"
    t.index ["cancellation_reason_type"], name: "index_orders_on_cancellation_reason_type"
    t.index ["cash_register_transaction_id"], name: "index_orders_on_cash_register_transaction_id"
    t.index ["coupon_id"], name: "index_orders_on_coupon_id"
    t.index ["created_by_user_id"], name: "index_orders_on_created_by_user_id"
    t.index ["customer_id"], name: "index_orders_on_customer_id"
    t.index ["deleted_at"], name: "index_orders_on_deleted_at"
    t.index ["delivered_at"], name: "index_orders_on_delivered_at"
    t.index ["delivery_person_user_id"], name: "index_orders_on_delivery_person_user_id"
    t.index ["group_id", "created_at"], name: "index_orders_on_group_id_and_created_at"
    t.index ["group_id", "customer_id"], name: "index_orders_on_group_id_and_customer_id"
    t.index ["group_id"], name: "index_orders_on_group_id"
    t.index ["left_for_delivery_at"], name: "index_orders_on_left_for_delivery_at"
    t.index ["review_token"], name: "index_orders_on_review_token", unique: true
    t.index ["scheduled_for"], name: "index_orders_on_pending_scheduled_for", where: "((scheduled_for IS NOT NULL) AND (scheduled_released_at IS NULL))"
    t.index ["shop_id", "cancelled_at"], name: "index_orders_on_shop_id_and_cancelled_at", where: "(cancelled_at IS NOT NULL)"
    t.index ["shop_id", "created_at"], name: "index_orders_on_shop_id_and_created_at"
    t.index ["shop_id", "customer_id"], name: "index_orders_on_shop_id_and_customer_id"
    t.index ["shop_id", "scheduled_for"], name: "index_orders_on_shop_id_and_scheduled_for", where: "(scheduled_for IS NOT NULL)"
    t.index ["shop_id", "status"], name: "index_orders_on_shop_id_and_status"
    t.index ["shop_id", "updated_at"], name: "index_orders_on_shop_id_and_updated_at"
    t.index ["shop_id"], name: "index_orders_on_shop_id"
    t.index ["table_session_id"], name: "index_orders_on_table_session_id"
    t.check_constraint "status = ANY (ARRAY[0, 1, 2, 3, 4, 5, 6, 7])", name: "check_status"
  end

  create_table "print_jobs", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.bigint "order_id", null: false
    t.string "receipt_mode", null: false
    t.string "font_size", default: "medium", null: false
    t.string "source", default: "manual", null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.text "error_message"
    t.datetime "claimed_at"
    t.datetime "printed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id", "receipt_mode"], name: "index_unique_automatic_print_jobs", unique: true, where: "((source)::text = 'automatic'::text)"
    t.index ["order_id"], name: "index_print_jobs_on_order_id"
    t.index ["shop_id", "status", "created_at"], name: "index_print_jobs_on_shop_id_and_status_and_created_at"
    t.index ["shop_id"], name: "index_print_jobs_on_shop_id"
  end

  create_table "shop_billing_configs", force: :cascade do |t|
    t.bigint "shop_id"
    t.string "asaas_customer_id"
    t.string "document"
    t.string "billing_email"
    t.boolean "billing_active", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "group_id", null: false
    t.index ["group_id"], name: "index_shop_billing_configs_on_group_id", unique: true
    t.index ["shop_id"], name: "index_shop_billing_configs_on_shop_id", unique: true
  end

  create_table "shop_delivery_configs", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.integer "delivery_fee_kind"
    t.float "amount"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.float "min_value_free_delivery"
    t.float "minimum_order_value"
    t.float "price_per_km"
    t.float "base_fee"
    t.decimal "latitude", precision: 10, scale: 7
    t.decimal "longitude", precision: 10, scale: 7
    t.string "location_address"
    t.decimal "max_delivery_distance_km", precision: 6, scale: 2
    t.integer "pickup_adjustment_type", default: 0, null: false
    t.decimal "pickup_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "pickup_value_type", default: 0, null: false
    t.boolean "accepts_delivery", default: true, null: false
    t.boolean "accepts_pickup", default: true, null: false
    t.integer "delivery_time_min", default: 30
    t.integer "delivery_time_max", default: 45
    t.index ["shop_id"], name: "index_shop_delivery_configs_on_shop_id", unique: true
  end

  create_table "shop_delivery_distance_tiers", force: :cascade do |t|
    t.bigint "shop_delivery_config_id", null: false
    t.decimal "min_km", precision: 6, scale: 2, null: false
    t.decimal "max_km", precision: 6, scale: 2
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "min_value_free_delivery", precision: 10, scale: 2
    t.index ["shop_delivery_config_id", "min_km"], name: "index_delivery_distance_tiers_on_config_and_min_km"
    t.index ["shop_delivery_config_id"], name: "index_shop_delivery_distance_tiers_on_shop_delivery_config_id"
  end

  create_table "shop_delivery_neighborhoods", force: :cascade do |t|
    t.bigint "shop_delivery_config_id", null: false
    t.string "name"
    t.float "amount"
    t.float "min_value_free_delivery"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_delivery_config_id"], name: "index_shop_delivery_neighborhoods_on_shop_delivery_config_id"
  end

  create_table "shop_groups", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.integer "status", default: 0, null: false
    t.boolean "billing_delinquent", default: false, null: false
    t.datetime "delinquent_since"
    t.string "referral_code", null: false
    t.bigint "referred_by_group_id"
    t.datetime "referred_at"
    t.boolean "commissions_blocked", default: false, null: false
    t.text "commissions_blocked_reason"
    t.datetime "commissions_blocked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["billing_delinquent"], name: "index_shop_groups_on_billing_delinquent"
    t.index ["referral_code"], name: "index_shop_groups_on_referral_code", unique: true
    t.index ["referred_by_group_id"], name: "index_shop_groups_on_referred_by_group_id"
    t.index ["slug"], name: "index_shop_groups_on_slug", unique: true
    t.index ["status"], name: "index_shop_groups_on_status"
  end

  create_table "shop_memberships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "shop_id", null: false
    t.integer "role", null: false
    t.jsonb "permissions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_id"], name: "index_shop_memberships_on_shop_id"
    t.index ["user_id", "shop_id"], name: "index_shop_memberships_on_user_id_and_shop_id", unique: true
    t.index ["user_id"], name: "index_shop_memberships_on_user_id"
  end

  create_table "shop_order_flow_configs", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.jsonb "statuses", default: ["received", "accepted", "in_preparation", "ready", "left_for_delivery", "delivered"], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_id"], name: "index_shop_order_flow_configs_on_shop_id", unique: true
  end

  create_table "shop_payment_configs", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.boolean "cash", default: true
    t.boolean "debit", default: true
    t.boolean "credit", default: true
    t.boolean "manual_pix", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "cash_adjustment_type", default: 0, null: false
    t.decimal "cash_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "cash_value_type", default: 0, null: false
    t.integer "debit_adjustment_type", default: 0, null: false
    t.decimal "debit_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "debit_value_type", default: 0, null: false
    t.integer "credit_adjustment_type", default: 0, null: false
    t.decimal "credit_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "credit_value_type", default: 0, null: false
    t.integer "manual_pix_adjustment_type", default: 0, null: false
    t.decimal "manual_pix_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "manual_pix_value_type", default: 0, null: false
    t.boolean "service_fee_enabled", default: false, null: false
    t.decimal "service_fee_percentage", precision: 5, scale: 2, default: "10.0", null: false
    t.boolean "asaas_pix", default: false, null: false
    t.string "asaas_api_key"
    t.string "asaas_webhook_token"
    t.integer "asaas_pix_adjustment_type", default: 0, null: false
    t.decimal "asaas_pix_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "asaas_pix_value_type", default: 0, null: false
    t.integer "asaas_pix_expiration_minutes", default: 30, null: false
    t.string "asaas_document"
    t.string "asaas_pix_customer_id"
    t.integer "manual_pix_payment_moment", default: 0, null: false
    t.string "pix_key"
    t.string "pix_key_otp"
    t.datetime "pix_key_otp_expires_at"
    t.boolean "store_credit", default: false, null: false
    t.integer "store_credit_adjustment_type", default: 0, null: false
    t.decimal "store_credit_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "store_credit_value_type", default: 0, null: false
    t.boolean "food_voucher", default: false, null: false
    t.integer "food_voucher_adjustment_type", default: 0, null: false
    t.decimal "food_voucher_adjustment_value", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "food_voucher_value_type", default: 0, null: false
    t.boolean "allow_split_payment", default: false, null: false
    t.boolean "cash_pdv", default: true, null: false
    t.boolean "debit_pdv", default: true, null: false
    t.boolean "credit_pdv", default: true, null: false
    t.boolean "manual_pix_pdv", default: false, null: false
    t.boolean "store_credit_pdv", default: false, null: false
    t.boolean "food_voucher_pdv", default: false, null: false
    t.string "payment_methods_order", default: [], null: false, array: true
    t.index ["shop_id"], name: "index_shop_payment_configs_on_shop_id"
  end

  create_table "shop_printer_configs", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.boolean "summary_enabled", default: true, null: false
    t.string "summary_automation", default: "manual", null: false
    t.string "summary_font_size", default: "medium", null: false
    t.boolean "complete_enabled", default: true, null: false
    t.string "complete_automation", default: "manual", null: false
    t.string "complete_font_size", default: "medium", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "summary_trigger", default: "received", null: false
    t.string "complete_trigger", default: "received", null: false
    t.boolean "complete_show_cnpj", default: true, null: false
    t.boolean "complete_show_address", default: true, null: false
    t.boolean "complete_show_phone", default: true, null: false
    t.string "print_target", default: "desktop", null: false
    t.jsonb "layout_config", default: {}, null: false
    t.jsonb "summary_template", default: {"after_items"=>["order_observation", "footer"], "item_fields"=>["item_name", "item_quantity", "item_subtotal", "item_observation"], "before_items"=>["order_number", "order_type", "order_datetime", "customer_name", "items_title"]}, null: false
    t.jsonb "complete_template", default: {"after_items"=>["order_observation", "subtotal", "delivery_fee", "discount", "adjustments", "total", "payment_method", "change_for", "footer"], "item_fields"=>["item_name", "item_quantity", "item_unit_price", "item_preparation", "item_assembly", "item_additions", "item_observation", "item_subtotal"], "before_items"=>["shop_name", "shop_address", "shop_document", "order_number", "order_datetime", "delivery_person", "customer_name", "customer_phone", "delivery_address", "delivery_neighborhood", "delivery_complement", "delivery_reference", "items_title"]}, null: false
    t.datetime "desktop_last_seen_at"
    t.datetime "mobile_bluetooth_last_seen_at"
    t.string "desktop_version"
    t.index ["shop_id"], name: "index_shop_printer_configs_on_shop_id", unique: true
    t.check_constraint "print_target::text = ANY (ARRAY['desktop'::character varying::text, 'mobile_bluetooth'::character varying::text])", name: "shop_printer_configs_print_target_check"
  end

  create_table "shop_reseller_configs", force: :cascade do |t|
    t.bigint "shop_id"
    t.string "pix_key"
    t.string "pix_key_type"
    t.string "document"
    t.string "bank_name"
    t.string "bank_agency"
    t.string "bank_account"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "group_id", null: false
    t.index ["group_id"], name: "index_shop_reseller_configs_on_group_id", unique: true
    t.index ["shop_id"], name: "index_shop_reseller_configs_on_shop_id", unique: true
  end

  create_table "shop_schedule_configs", force: :cascade do |t|
    t.boolean "sunday_active"
    t.time "sunday_open"
    t.time "sunday_close"
    t.boolean "monday_active"
    t.time "monday_open"
    t.time "monday_close"
    t.boolean "tuesday_active"
    t.time "tuesday_open"
    t.time "tuesday_close"
    t.boolean "wednesday_active"
    t.time "wednesday_open"
    t.time "wednesday_close"
    t.boolean "thursday_active"
    t.time "thursday_open"
    t.time "thursday_close"
    t.boolean "friday_active"
    t.time "friday_open"
    t.time "friday_close"
    t.boolean "saturday_active"
    t.time "saturday_open"
    t.time "saturday_close"
    t.bigint "shop_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.time "sunday_second_open"
    t.time "sunday_second_close"
    t.time "monday_second_open"
    t.time "monday_second_close"
    t.time "tuesday_second_open"
    t.time "tuesday_second_close"
    t.time "wednesday_second_open"
    t.time "wednesday_second_close"
    t.time "thursday_second_open"
    t.time "thursday_second_close"
    t.time "friday_second_open"
    t.time "friday_second_close"
    t.time "saturday_second_open"
    t.time "saturday_second_close"
    t.index ["shop_id"], name: "index_shop_schedule_configs_on_shop_id"
  end

  create_table "shop_working_schedule_days", force: :cascade do |t|
    t.bigint "shop_working_schedule_id", null: false
    t.integer "day_of_week", null: false
    t.time "open"
    t.time "close"
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.time "second_open"
    t.time "second_close"
    t.index ["shop_working_schedule_id", "day_of_week"], name: "index_working_schedule_days_unique", unique: true
    t.index ["shop_working_schedule_id"], name: "index_shop_working_schedule_days_on_shop_working_schedule_id"
  end

  create_table "shop_working_schedules", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "active", default: false, null: false
    t.bigint "shop_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_id"], name: "index_shop_working_schedules_on_shop_id"
  end

  create_table "shops", force: :cascade do |t|
    t.string "name"
    t.string "cellphone"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "slug"
    t.string "address"
    t.text "description"
    t.boolean "billing_delinquent", default: false
    t.datetime "delinquent_since"
    t.boolean "approved", default: false, null: false
    t.datetime "approved_at"
    t.string "email"
    t.text "whatsapp_order_confirmation_template"
    t.boolean "auto_accept_orders", default: false, null: false
    t.boolean "auto_open_cash_register", default: false, null: false
    t.time "auto_open_cash_register_time"
    t.string "auto_open_cash_register_job_id"
    t.text "welcome_message"
    t.string "banner_text"
    t.boolean "banner_active", default: false, null: false
    t.string "header_color"
    t.string "background_color"
    t.string "group_color"
    t.integer "catalog_layout", default: 0, null: false
    t.string "accent_color"
    t.integer "estimated_prep_time", default: 30
    t.integer "estimated_delivery_time", default: 40
    t.integer "business_category", default: 0, null: false
    t.bigint "default_delivery_person_id"
    t.float "latitude"
    t.float "longitude"
    t.string "referral_code"
    t.bigint "referred_by_shop_id"
    t.datetime "referred_at"
    t.boolean "commissions_blocked", default: false, null: false
    t.text "commissions_blocked_reason"
    t.datetime "commissions_blocked_at"
    t.string "address_street"
    t.string "address_number"
    t.string "address_complement"
    t.string "address_neighborhood"
    t.string "address_city"
    t.string "address_state"
    t.integer "barcode_not_found_action", default: 0, null: false
    t.integer "scale_label_mode", default: 0, null: false
    t.integer "scheduling_mode", default: 0, null: false
    t.integer "scheduling_min_lead_minutes", default: 30, null: false
    t.integer "scheduling_max_days", default: 7, null: false
    t.integer "scheduling_slot_minutes", default: 30, null: false
    t.jsonb "statement_periods", default: [], null: false
    t.string "status_text_color"
    t.datetime "blocked_at"
    t.text "blocked_reason"
    t.bigint "group_id", null: false
    t.integer "status", default: 0, null: false
    t.integer "display_order", default: 0, null: false
    t.index "group_id, lower(btrim((name)::text))", name: "index_shops_on_group_id_and_normalized_name", unique: true
    t.index ["billing_delinquent"], name: "index_shops_on_billing_delinquent"
    t.index ["default_delivery_person_id"], name: "index_shops_on_default_delivery_person_id"
    t.index ["group_id", "slug"], name: "index_shops_on_group_id_and_slug", unique: true
    t.index ["group_id", "status", "display_order"], name: "index_shops_on_group_status_order"
    t.index ["group_id"], name: "index_shops_on_group_id"
    t.index ["referral_code"], name: "index_shops_on_referral_code", unique: true
    t.index ["referred_by_shop_id"], name: "index_shops_on_referred_by_shop_id"
  end

  create_table "super_admins", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_super_admins_on_email", unique: true
  end

  create_table "table_sessions", force: :cascade do |t|
    t.bigint "table_id", null: false
    t.bigint "shop_id", null: false
    t.bigint "opened_by_id"
    t.bigint "closed_by_id"
    t.datetime "opened_at", null: false
    t.datetime "closed_at"
    t.integer "status", default: 0, null: false
    t.string "customer_name"
    t.integer "customer_count", default: 1
    t.text "notes"
    t.decimal "total_amount", precision: 10, scale: 2, default: "0.0"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "service_fee_amount", precision: 10, scale: 2
    t.index ["closed_by_id"], name: "index_table_sessions_on_closed_by_id"
    t.index ["opened_by_id"], name: "index_table_sessions_on_opened_by_id"
    t.index ["shop_id", "status"], name: "index_table_sessions_on_shop_id_and_status"
    t.index ["shop_id"], name: "index_table_sessions_on_shop_id"
    t.index ["table_id", "status"], name: "index_table_sessions_on_table_id_and_status"
    t.index ["table_id"], name: "index_table_sessions_on_table_id"
  end

  create_table "tables", force: :cascade do |t|
    t.bigint "shop_id", null: false
    t.integer "number", null: false
    t.string "label"
    t.integer "capacity", default: 4
    t.float "position_x", default: 0.0
    t.float "position_y", default: 0.0
    t.boolean "active", default: true, null: false
    t.integer "shape", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shop_id", "number"], name: "index_tables_on_shop_id_and_number", unique: true
    t.index ["shop_id"], name: "index_tables_on_shop_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.string "password_digest"
    t.integer "role"
    t.bigint "shop_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.jsonb "permissions"
    t.string "phone"
    t.bigint "group_id", null: false
    t.index "lower(btrim((email)::text))", name: "index_users_on_normalized_email", unique: true
    t.index ["group_id"], name: "index_users_on_group_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token"
    t.index ["shop_id"], name: "index_users_on_shop_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "cash_register_transactions", "cash_registers"
  add_foreign_key "cash_registers", "shops"
  add_foreign_key "catalog_categories", "shops"
  add_foreign_key "catalog_complement_groups", "shops"
  add_foreign_key "catalog_complement_options", "catalog_complement_groups"
  add_foreign_key "catalog_groups", "catalog_categories"
  add_foreign_key "catalog_groups", "shops"
  add_foreign_key "catalog_item_extras", "catalog_items"
  add_foreign_key "catalog_item_prepare_methods", "catalog_items"
  add_foreign_key "catalog_item_step_options", "catalog_item_steps"
  add_foreign_key "catalog_item_steps", "catalog_items"
  add_foreign_key "catalog_items", "catalog_groups"
  add_foreign_key "catalog_items", "shops"
  add_foreign_key "catalog_items_complement_groups", "catalog_complement_groups"
  add_foreign_key "catalog_items_complement_groups", "catalog_items"
  add_foreign_key "catalog_items_free_delivery_neighborhoods", "catalog_items", on_delete: :cascade
  add_foreign_key "catalog_items_free_delivery_neighborhoods", "shop_delivery_neighborhoods", on_delete: :cascade
  add_foreign_key "catalog_items_ingredients", "catalog_items"
  add_foreign_key "catalog_items_ingredients", "ingredients"
  add_foreign_key "commission_payouts", "shop_groups", column: "group_id"
  add_foreign_key "commission_payouts", "shops"
  add_foreign_key "commissions", "monthly_charges"
  add_foreign_key "commissions", "shop_groups", column: "referred_group_id"
  add_foreign_key "commissions", "shop_groups", column: "referrer_group_id"
  add_foreign_key "commissions", "shops", column: "referred_shop_id"
  add_foreign_key "commissions", "shops", column: "referrer_shop_id"
  add_foreign_key "coupons", "shops"
  add_foreign_key "customer_addresses", "customers"
  add_foreign_key "customer_addresses", "shop_delivery_neighborhoods"
  add_foreign_key "customer_addresses", "shop_groups", column: "group_id"
  add_foreign_key "customer_addresses", "shops"
  add_foreign_key "customers", "shop_groups", column: "group_id"
  add_foreign_key "group_memberships", "shop_groups", column: "group_id"
  add_foreign_key "group_memberships", "users"
  add_foreign_key "ingredients", "shops"
  add_foreign_key "monthly_charges", "shop_groups", column: "group_id"
  add_foreign_key "monthly_charges", "shops"
  add_foreign_key "order_addresses", "orders"
  add_foreign_key "order_addresses", "shop_delivery_neighborhoods", on_delete: :nullify
  add_foreign_key "order_item_complements", "catalog_complement_options"
  add_foreign_key "order_item_complements", "order_items"
  add_foreign_key "order_item_extras", "catalog_item_extras", on_delete: :nullify
  add_foreign_key "order_item_extras", "order_items"
  add_foreign_key "order_item_prepare_methods", "catalog_item_prepare_methods", on_delete: :nullify
  add_foreign_key "order_item_prepare_methods", "order_items"
  add_foreign_key "order_item_steps", "catalog_item_step_options", on_delete: :nullify
  add_foreign_key "order_item_steps", "catalog_item_steps", on_delete: :nullify
  add_foreign_key "order_item_steps", "order_items"
  add_foreign_key "order_items", "orders"
  add_foreign_key "order_payments", "orders"
  add_foreign_key "order_reviews", "customers"
  add_foreign_key "order_reviews", "orders"
  add_foreign_key "order_reviews", "shops"
  add_foreign_key "orders", "cash_register_transactions"
  add_foreign_key "orders", "coupons"
  add_foreign_key "orders", "customers"
  add_foreign_key "orders", "shop_groups", column: "group_id"
  add_foreign_key "orders", "shops"
  add_foreign_key "orders", "table_sessions"
  add_foreign_key "orders", "users", column: "created_by_user_id"
  add_foreign_key "orders", "users", column: "delivery_person_user_id"
  add_foreign_key "print_jobs", "orders"
  add_foreign_key "print_jobs", "shops"
  add_foreign_key "shop_billing_configs", "shop_groups", column: "group_id"
  add_foreign_key "shop_billing_configs", "shops"
  add_foreign_key "shop_delivery_configs", "shops"
  add_foreign_key "shop_delivery_distance_tiers", "shop_delivery_configs"
  add_foreign_key "shop_delivery_neighborhoods", "shop_delivery_configs"
  add_foreign_key "shop_groups", "shop_groups", column: "referred_by_group_id"
  add_foreign_key "shop_memberships", "shops"
  add_foreign_key "shop_memberships", "users"
  add_foreign_key "shop_order_flow_configs", "shops"
  add_foreign_key "shop_payment_configs", "shops"
  add_foreign_key "shop_printer_configs", "shops"
  add_foreign_key "shop_reseller_configs", "shop_groups", column: "group_id"
  add_foreign_key "shop_reseller_configs", "shops"
  add_foreign_key "shop_schedule_configs", "shops"
  add_foreign_key "shop_working_schedule_days", "shop_working_schedules"
  add_foreign_key "shop_working_schedules", "shops"
  add_foreign_key "shops", "shop_groups", column: "group_id"
  add_foreign_key "shops", "shops", column: "referred_by_shop_id"
  add_foreign_key "shops", "users", column: "default_delivery_person_id"
  add_foreign_key "table_sessions", "shops"
  add_foreign_key "table_sessions", "tables"
  add_foreign_key "table_sessions", "users", column: "closed_by_id"
  add_foreign_key "table_sessions", "users", column: "opened_by_id"
  add_foreign_key "tables", "shops"
  add_foreign_key "users", "shop_groups", column: "group_id"
  add_foreign_key "users", "shops"
end
