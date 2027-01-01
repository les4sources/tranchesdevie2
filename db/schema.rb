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

ActiveRecord::Schema[8.1].define(version: 2027_01_01_140000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_pages", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_admin_pages_on_slug", unique: true
  end

  create_table "artisan_revenue_shares", force: :cascade do |t|
    t.date "active_from", null: false
    t.bigint "artisan_id", null: false
    t.datetime "created_at", null: false
    t.decimal "percent", precision: 6, scale: 3, null: false
    t.datetime "updated_at", null: false
    t.index ["artisan_id", "active_from"], name: "index_artisan_revenue_shares_on_artisan_id_and_active_from"
    t.index ["artisan_id"], name: "index_artisan_revenue_shares_on_artisan_id"
  end

  create_table "artisans", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "bake_day_artisans", force: :cascade do |t|
    t.bigint "artisan_id", null: false
    t.bigint "bake_day_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["artisan_id"], name: "index_bake_day_artisans_on_artisan_id"
    t.index ["bake_day_id", "artisan_id"], name: "index_bake_day_artisans_on_bake_day_id_and_artisan_id", unique: true
    t.index ["bake_day_id"], name: "index_bake_day_artisans_on_bake_day_id"
  end

  create_table "bake_day_pickup_locations", force: :cascade do |t|
    t.bigint "bake_day_id", null: false
    t.datetime "created_at", null: false
    t.bigint "pickup_location_id", null: false
    t.datetime "updated_at", null: false
    t.index ["bake_day_id", "pickup_location_id"], name: "index_bake_day_pickup_locations_on_pair", unique: true
    t.index ["bake_day_id"], name: "index_bake_day_pickup_locations_on_bake_day_id"
    t.index ["pickup_location_id"], name: "index_bake_day_pickup_locations_on_pickup_location_id"
  end

  create_table "bake_day_sales_locations", force: :cascade do |t|
    t.bigint "bake_day_id", null: false
    t.datetime "created_at", null: false
    t.bigint "sales_location_id", null: false
    t.datetime "updated_at", null: false
    t.index ["bake_day_id", "sales_location_id"], name: "index_bake_day_sales_locations_on_pair", unique: true
    t.index ["bake_day_id"], name: "index_bake_day_sales_locations_on_bake_day_id"
    t.index ["sales_location_id"], name: "index_bake_day_sales_locations_on_sales_location_id"
  end

  create_table "bake_days", force: :cascade do |t|
    t.date "baked_on", null: false
    t.datetime "created_at", null: false
    t.timestamptz "cut_off_at", null: false
    t.boolean "draft", default: false, null: false
    t.text "internal_note"
    t.boolean "market_day", default: false, null: false
    t.integer "oven_batch_plan"
    t.datetime "oven_batch_plan_decided_at"
    t.datetime "updated_at", null: false
    t.index ["baked_on"], name: "index_bake_days_on_baked_on", unique: true
    t.index ["draft"], name: "index_bake_days_on_draft"
  end

  create_table "batches", force: :cascade do |t|
    t.bigint "bake_day_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["bake_day_id", "position"], name: "index_batches_on_bake_day_id_and_position"
    t.index ["bake_day_id"], name: "index_batches_on_bake_day_id"
  end

  create_table "bread_bag_prices", force: :cascade do |t|
    t.date "active_from", null: false
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_from"], name: "index_bread_bag_prices_on_active_from"
  end

  create_table "customer_groups", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.bigint "group_id", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "group_id"], name: "idx_customer_groups_unique", unique: true
    t.index ["customer_id"], name: "index_customer_groups_on_customer_id"
    t.index ["group_id"], name: "index_customer_groups_on_group_id"
  end

  create_table "customers", force: :cascade do |t|
    t.boolean "billable", default: false, null: false
    t.datetime "calendar_intro_seen_at"
    t.boolean "cash_payment_allowed", default: false, null: false
    t.datetime "created_at", null: false
    t.boolean "delivered_by_bakery", default: false, null: false
    t.string "email"
    t.boolean "email_opt_out", default: false, null: false
    t.string "first_name", null: false
    t.string "last_name"
    t.string "legal_name"
    t.string "locality"
    t.datetime "locality_prompt_dismissed_at"
    t.string "phone_e164"
    t.boolean "skip_wallet_check", default: false, null: false
    t.boolean "sms_opt_out", default: false, null: false
    t.datetime "updated_at", null: false
    t.index "lower((email)::text)", name: "index_customers_on_lower_email_unique", unique: true, where: "((email IS NOT NULL) AND ((email)::text <> ''::text))"
    t.index "lower((locality)::text)", name: "index_customers_on_lower_locality"
    t.index ["phone_e164"], name: "index_customers_on_phone_e164", unique: true, where: "(phone_e164 IS NOT NULL)"
  end

  create_table "email_messages", force: :cascade do |t|
    t.text "body_html", null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id"
    t.integer "direction", default: 0, null: false
    t.string "from_email", null: false
    t.integer "kind", default: 0, null: false
    t.string "message_id"
    t.bigint "order_id"
    t.bigint "party_request_id"
    t.datetime "sent_at"
    t.string "subject"
    t.string "to_email", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_email_messages_on_customer_id"
    t.index ["kind"], name: "index_email_messages_on_kind"
    t.index ["message_id"], name: "index_email_messages_on_message_id"
    t.index ["order_id"], name: "index_email_messages_on_order_id"
    t.index ["party_request_id"], name: "index_email_messages_on_party_request_id"
  end

  create_table "flour_prices", force: :cascade do |t|
    t.date "active_from", null: false
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.bigint "flour_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "purchase_item_id"
    t.index ["flour_id", "active_from"], name: "index_flour_prices_on_flour_id_and_active_from"
    t.index ["flour_id"], name: "index_flour_prices_on_flour_id"
    t.index ["purchase_item_id"], name: "index_flour_prices_on_purchase_item_id"
  end

  create_table "flours", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.decimal "flour_ratio", precision: 10, scale: 5, default: "0.532", null: false
    t.string "grade"
    t.integer "kneader_limit_grams"
    t.decimal "levain_ratio", precision: 10, scale: 5, default: "0.12", null: false
    t.string "levain_type", default: "froment", null: false
    t.string "name", null: false
    t.text "notes"
    t.string "origin"
    t.integer "position", default: 0
    t.integer "price_per_kg_cents"
    t.decimal "salt_ratio", precision: 10, scale: 5, default: "0.012", null: false
    t.datetime "updated_at", null: false
    t.decimal "water_ratio", precision: 10, scale: 5, default: "0.391", null: false
    t.boolean "feeds_levain", default: false, null: false
    t.bigint "price_flour_id"
    t.index ["deleted_at"], name: "index_flours_on_deleted_at"
    t.index ["name"], name: "index_flours_on_name", unique: true, where: "(deleted_at IS NULL)"
    t.index ["price_flour_id"], name: "index_flours_on_price_flour_id"
  end

  create_table "group_product_discounts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "discount_kind", default: "percent", null: false
    t.integer "discount_value", default: 0, null: false
    t.bigint "group_id", null: false
    t.bigint "product_id"
    t.bigint "product_variant_id"
    t.datetime "updated_at", null: false
    t.index ["group_id", "product_id"], name: "index_gpd_unique_group_product", unique: true, where: "(product_variant_id IS NULL)"
    t.index ["group_id", "product_variant_id"], name: "index_gpd_unique_group_variant", unique: true, where: "(product_variant_id IS NOT NULL)"
    t.index ["group_id"], name: "index_group_product_discounts_on_group_id"
    t.index ["product_id"], name: "index_group_product_discounts_on_product_id"
    t.index ["product_variant_id"], name: "index_group_product_discounts_on_product_variant_id"
  end

  create_table "groups", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "discount_percent", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "ingredient_prices", force: :cascade do |t|
    t.date "active_from", null: false
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.bigint "ingredient_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "purchase_item_id"
    t.index ["ingredient_id", "active_from"], name: "index_ingredient_prices_on_ingredient_id_and_active_from"
    t.index ["ingredient_id"], name: "index_ingredient_prices_on_ingredient_id"
    t.index ["purchase_item_id"], name: "index_ingredient_prices_on_purchase_item_id"
  end

  create_table "ingredients", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "name", null: false
    t.integer "position", default: 0
    t.integer "unit_type", default: 0, null: false
    t.datetime "updated_at", null: false
    t.boolean "panification_salt", default: false, null: false
    t.index ["deleted_at"], name: "index_ingredients_on_deleted_at"
    t.index ["name"], name: "index_ingredients_on_name", unique: true, where: "(deleted_at IS NULL)"
  end

  create_table "invoice_orders", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "invoice_id", null: false
    t.bigint "order_id", null: false
    t.datetime "updated_at", null: false
    t.index ["invoice_id", "order_id"], name: "index_invoice_orders_on_invoice_id_and_order_id", unique: true
    t.index ["invoice_id"], name: "index_invoice_orders_on_invoice_id"
    t.index ["order_id"], name: "index_invoice_orders_on_order_id"
  end

  create_table "invoices", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.date "issued_on", null: false
    t.string "number", null: false
    t.date "period_end"
    t.date "period_start"
    t.integer "subtotal_cents", default: 0, null: false
    t.integer "total_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.integer "vat_cents", default: 0, null: false
    t.decimal "vat_rate", precision: 5, scale: 2, default: "0.0", null: false
    t.index ["customer_id"], name: "index_invoices_on_customer_id"
    t.index ["issued_on"], name: "index_invoices_on_issued_on"
    t.index ["number"], name: "index_invoices_on_number", unique: true
  end

  create_table "mold_types", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.integer "limit", null: false
    t.string "name", null: false
    t.integer "position", default: 0
    t.integer "stock"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_mold_types_on_deleted_at"
    t.index ["name"], name: "index_mold_types_on_name", unique: true, where: "(deleted_at IS NULL)"
  end

  create_table "notification_settings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ready_email_subject"
    t.text "ready_sms_body"
    t.text "ready_sms_body_unpaid"
    t.datetime "updated_at", null: false
  end

  create_table "order_issue_items", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "order_issue_id", null: false
    t.bigint "order_item_id", null: false
    t.integer "qty", default: 1, null: false
    t.datetime "updated_at", null: false
    t.index ["order_issue_id"], name: "index_order_issue_items_on_order_issue_id"
    t.index ["order_item_id"], name: "index_order_issue_items_on_order_item_id"
  end

  create_table "order_issues", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.text "description", null: false
    t.bigint "order_id", null: false
    t.datetime "resolved_at"
    t.string "resolved_by"
    t.integer "state", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_order_issues_on_customer_id"
    t.index ["order_id"], name: "index_order_issues_on_order_id"
    t.index ["state"], name: "index_order_issues_on_state"
  end

  create_table "order_items", force: :cascade do |t|
    t.bigint "batch_id"
    t.datetime "created_at", null: false
    t.bigint "order_id", null: false
    t.bigint "product_variant_id", null: false
    t.integer "qty", null: false
    t.integer "unit_price_cents", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id"], name: "index_order_items_on_batch_id"
    t.index ["order_id"], name: "index_order_items_on_order_id"
    t.index ["product_variant_id"], name: "index_order_items_on_product_variant_id"
  end

  create_table "orders", force: :cascade do |t|
    t.bigint "bake_day_id"
    t.string "cancelled_by"
    t.bigint "claudy_note_id"
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.text "customer_note"
    t.string "group_name"
    t.integer "invoice_status", default: 0, null: false
    t.boolean "manually_added", default: false, null: false
    t.integer "offline_payment_method"
    t.string "order_number", null: false
    t.datetime "paid_at"
    t.bigint "party_event_id"
    t.datetime "payment_due_at"
    t.string "payment_intent_id"
    t.datetime "payment_prompted_at"
    t.datetime "payment_reminded_at"
    t.integer "payment_status", default: 0, null: false
    t.bigint "pickup_location_id", null: false
    t.string "public_token", limit: 24, null: false
    t.boolean "requires_invoice", default: false, null: false
    t.integer "source", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.integer "total_cents", null: false
    t.datetime "updated_at", null: false
    t.index ["bake_day_id"], name: "index_orders_on_bake_day_id"
    t.index ["customer_id"], name: "index_orders_on_customer_id"
    t.index ["order_number"], name: "index_orders_on_order_number", unique: true
    t.index ["party_event_id"], name: "index_orders_on_party_event_id"
    t.index ["payment_due_at"], name: "index_orders_on_payment_due_at", where: "(payment_due_at IS NOT NULL)"
    t.index ["payment_intent_id"], name: "index_orders_on_payment_intent_id", unique: true, where: "(payment_intent_id IS NOT NULL)"
    t.index ["payment_status"], name: "index_orders_on_payment_status"
    t.index ["pickup_location_id"], name: "index_orders_on_pickup_location_id"
    t.index ["public_token"], name: "index_orders_on_public_token", unique: true
    t.index ["source"], name: "index_orders_on_source"
    t.index ["status"], name: "index_orders_on_status"
  end

  create_table "partial_refund_items", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.bigint "order_item_id", null: false
    t.bigint "partial_refund_id", null: false
    t.integer "qty", null: false
    t.datetime "updated_at", null: false
    t.index ["order_item_id"], name: "index_partial_refund_items_on_order_item_id"
    t.index ["partial_refund_id"], name: "index_partial_refund_items_on_partial_refund_id"
  end

  create_table "partial_refunds", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.integer "channel", null: false
    t.datetime "created_at", null: false
    t.bigint "order_id", null: false
    t.bigint "order_issue_id"
    t.text "reason"
    t.string "stripe_refund_id"
    t.datetime "updated_at", null: false
    t.bigint "wallet_transaction_id"
    t.index ["order_id"], name: "index_partial_refunds_on_order_id"
    t.index ["order_issue_id"], name: "index_partial_refunds_on_order_issue_id"
    t.index ["stripe_refund_id"], name: "index_partial_refunds_on_stripe_refund_id", unique: true, where: "(stripe_refund_id IS NOT NULL)"
    t.index ["wallet_transaction_id"], name: "index_partial_refunds_on_wallet_transaction_id"
  end

  create_table "party_events", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.bigint "bread_batch_id"
    t.integer "capacity"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.date "held_on", null: false
    t.integer "historical_adults"
    t.integer "historical_children"
    t.integer "historical_fees_cents"
    t.string "historical_source"
    t.integer "historical_sourciers"
    t.integer "kind", null: false
    t.integer "menu", default: 0, null: false
    t.datetime "registration_closes_at"
    t.integer "slot"
    t.string "title"
    t.datetime "updated_at", null: false
    t.index ["bread_batch_id"], name: "index_party_events_on_bread_batch_id"
    t.index ["deleted_at"], name: "index_party_events_on_deleted_at"
    t.index ["held_on"], name: "index_party_events_on_held_on"
    t.index ["kind", "held_on"], name: "index_party_events_on_kind_and_held_on"
  end

  create_table "party_openings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "opened_on", null: false
    t.string "reason"
    t.datetime "updated_at", null: false
    t.index ["opened_on"], name: "index_party_openings_on_opened_on", unique: true
  end

  create_table "party_participants", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email"
    t.boolean "external_paid", default: false, null: false
    t.string "external_reference"
    t.string "external_ticket_label"
    t.string "first_name"
    t.string "last_name"
    t.bigint "party_event_id", null: false
    t.integer "price_cents"
    t.string "ticket_kind", null: false
    t.datetime "updated_at", null: false
    t.index ["party_event_id", "external_reference", "last_name", "first_name", "ticket_kind"], name: "index_party_participants_uniqueness", unique: true
    t.index ["party_event_id"], name: "index_party_participants_on_party_event_id"
  end

  create_table "party_request_items", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "discount_cents", default: 0, null: false
    t.bigint "party_request_id", null: false
    t.bigint "product_variant_id", null: false
    t.integer "qty", null: false
    t.integer "unit_price_cents", null: false
    t.datetime "updated_at", null: false
    t.index ["party_request_id"], name: "index_party_request_items_on_party_request_id"
    t.index ["product_variant_id"], name: "index_party_request_items_on_product_variant_id"
  end

  create_table "party_requests", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.text "customer_note", null: false
    t.datetime "decided_at"
    t.string "decided_by"
    t.text "decision_reason"
    t.integer "estimated_persons"
    t.boolean "forfait", default: true, null: false
    t.string "group_name"
    t.date "held_on", null: false
    t.bigint "order_id"
    t.string "public_token", limit: 24, null: false
    t.datetime "reminded_at"
    t.integer "slot", null: false
    t.integer "state", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_party_requests_on_customer_id"
    t.index ["held_on", "slot"], name: "index_party_requests_on_held_on_and_slot"
    t.index ["order_id"], name: "index_party_requests_on_order_id"
    t.index ["public_token"], name: "index_party_requests_on_public_token", unique: true
    t.index ["state"], name: "index_party_requests_on_state"
  end

  create_table "party_slot_blocks", force: :cascade do |t|
    t.date "blocked_on", null: false
    t.datetime "created_at", null: false
    t.string "reason"
    t.integer "slot"
    t.datetime "updated_at", null: false
    t.index ["blocked_on", "slot"], name: "index_party_slot_blocks_on_blocked_on_and_slot", unique: true
  end

  create_table "payments", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "order_id", null: false
    t.integer "status", default: 0, null: false
    t.integer "stripe_fee_cents"
    t.string "stripe_payment_intent_id", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_payments_on_order_id", unique: true
    t.index ["status"], name: "index_payments_on_status"
    t.index ["stripe_payment_intent_id"], name: "index_payments_on_stripe_payment_intent_id", unique: true
  end

  create_table "phone_verifications", force: :cascade do |t|
    t.integer "attempts_count", default: 0, null: false
    t.string "code", limit: 6, null: false
    t.datetime "created_at", null: false
    t.string "email"
    t.datetime "expires_at", null: false
    t.string "phone_e164"
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_phone_verifications_on_code"
    t.index ["email"], name: "index_phone_verifications_on_email"
    t.index ["phone_e164"], name: "index_phone_verifications_on_phone_e164"
  end

  create_table "pickup_locations", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.boolean "default", default: false, null: false
    t.datetime "deleted_at"
    t.text "description"
    t.string "name", null: false
    t.text "pickup_instructions"
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["default"], name: "index_pickup_locations_on_single_default", unique: true, where: "((\"default\" = true) AND (deleted_at IS NULL))"
    t.index ["deleted_at"], name: "index_pickup_locations_on_deleted_at"
  end

  create_table "product_availabilities", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "end_on"
    t.bigint "product_variant_id", null: false
    t.date "start_on", null: false
    t.datetime "updated_at", null: false
    t.index ["product_variant_id"], name: "index_product_availabilities_on_product_variant_id"
    t.index ["start_on", "end_on"], name: "index_product_availabilities_on_start_on_and_end_on"
  end

  create_table "product_flours", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "flour_id", null: false
    t.integer "percentage", null: false
    t.bigint "product_id", null: false
    t.datetime "updated_at", null: false
    t.index ["flour_id"], name: "index_product_flours_on_flour_id"
    t.index ["product_id", "flour_id"], name: "index_product_flours_on_product_id_and_flour_id", unique: true
    t.index ["product_id"], name: "index_product_flours_on_product_id"
  end

  create_table "product_images", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "position"
    t.bigint "product_id", null: false
    t.bigint "product_variant_id"
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_product_images_on_product_id"
    t.index ["product_variant_id", "position"], name: "index_product_images_on_variant_and_position"
    t.index ["product_variant_id"], name: "index_product_images_on_product_variant_id"
  end

  create_table "product_pickup_location_exclusions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "pickup_location_id", null: false
    t.bigint "product_id", null: false
    t.datetime "updated_at", null: false
    t.index ["pickup_location_id"], name: "index_product_pickup_location_exclusions_on_pickup_location_id"
    t.index ["product_id", "pickup_location_id"], name: "index_product_pickup_exclusions_on_pair", unique: true
    t.index ["product_id"], name: "index_product_pickup_location_exclusions_on_product_id"
  end

  create_table "product_variants", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.integer "available_weekdays", default: [], null: false, array: true
    t.string "channel", default: "store", null: false
    t.datetime "created_at", null: false
    t.integer "flour_quantity"
    t.bigint "mold_type_id"
    t.string "name", null: false
    t.integer "party_four_sources_base_cents"
    t.integer "price_cents", null: false
    t.bigint "product_id", null: false
    t.boolean "track_capacity_separately", default: false, null: false
    t.datetime "updated_at", null: false
    t.boolean "automatic_cost_price", default: true, null: false
    t.index ["mold_type_id"], name: "index_product_variants_on_mold_type_id"
    t.index ["product_id"], name: "index_product_variants_on_product_id"
  end

  create_table "production_settings", force: :cascade do |t|
    t.bigint "camembert_bread_variant_id"
    t.datetime "created_at", null: false
    t.integer "market_day_oven_capacity_grams", default: 165000, null: false
    t.integer "oven_capacity_grams", default: 110000, null: false
    t.integer "private_party_slot_capacity", default: 2, null: false
    t.datetime "updated_at", null: false
    t.index ["camembert_bread_variant_id"], name: "index_production_settings_on_camembert_bread_variant_id"
  end

  create_table "products", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.integer "category", default: 0, null: false
    t.string "channel", default: "store", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.string "flour"
    t.integer "flour_quantity"
    t.integer "internal_category", default: 0, null: false
    t.string "name", null: false
    t.integer "pizza_party_role", default: 0, null: false
    t.integer "position", default: 0
    t.string "short_name"
    t.datetime "updated_at", null: false
    t.index ["category", "position", "name"], name: "index_products_on_category_and_position_and_name"
    t.index ["category"], name: "index_products_on_category"
    t.index ["deleted_at"], name: "index_products_on_deleted_at"
    t.index ["internal_category"], name: "index_products_on_internal_category"
  end

  create_table "purchase_items", force: :cascade do |t|
    t.bigint "purchase_id", null: false
    t.string "purchasable_type"
    t.bigint "purchasable_id"
    t.decimal "quantity", precision: 12, scale: 3
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "expense_category"
    t.string "description"
    t.index ["purchasable_type", "purchasable_id"], name: "index_purchase_items_on_purchasable"
    t.index ["purchase_id"], name: "index_purchase_items_on_purchase_id"
  end

  create_table "purchases", force: :cascade do |t|
    t.bigint "supplier_id", null: false
    t.date "purchased_on", null: false
    t.string "reference"
    t.integer "claudy_invoice_id"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["purchased_on"], name: "index_purchases_on_purchased_on"
    t.index ["supplier_id"], name: "index_purchases_on_supplier_id"
  end

  create_table "revenue_parameters", force: :cascade do |t|
    t.date "active_from", null: false
    t.datetime "created_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", null: false
    t.index ["key", "active_from"], name: "index_revenue_parameters_on_key_and_active_from"
  end

  create_table "revenue_partnership_memberships", force: :cascade do |t|
    t.bigint "artisan_id", null: false
    t.datetime "created_at", null: false
    t.bigint "revenue_partnership_id", null: false
    t.datetime "updated_at", null: false
    t.decimal "weight", precision: 8, scale: 3, default: "1.0", null: false
    t.index ["artisan_id"], name: "index_partnership_memberships_on_artisan_uniqueness", unique: true
    t.index ["revenue_partnership_id"], name: "idx_on_revenue_partnership_id_1c2b27e305"
  end

  create_table "revenue_partnerships", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
  end

  create_table "sales_location_costs", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.bigint "sales_location_id", null: false
    t.datetime "updated_at", null: false
    t.date "valid_from", null: false
    t.date "valid_until"
    t.index ["sales_location_id", "valid_from"], name: "index_sales_location_costs_on_sales_location_id_and_valid_from"
    t.index ["sales_location_id"], name: "index_sales_location_costs_on_sales_location_id"
  end

  create_table "sales_locations", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_sales_locations_on_deleted_at"
    t.index ["name"], name: "index_sales_locations_on_name_unique", unique: true, where: "(deleted_at IS NULL)"
  end

  create_table "sms_messages", force: :cascade do |t|
    t.date "baked_on"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id"
    t.integer "direction", default: 0, null: false
    t.string "external_id"
    t.string "from_e164", null: false
    t.integer "kind", default: 0, null: false
    t.datetime "sent_at"
    t.string "to_e164", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_sms_messages_on_customer_id"
    t.index ["direction"], name: "index_sms_messages_on_direction"
    t.index ["external_id"], name: "index_sms_messages_on_external_id"
    t.index ["kind"], name: "index_sms_messages_on_kind"
    t.index ["to_e164"], name: "index_sms_messages_on_to_e164"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "stripe_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "event_id", null: false
    t.string "event_type", null: false
    t.jsonb "payload"
    t.datetime "processed_at", precision: nil
    t.bigint "tenant_id"
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_stripe_events_on_event_id", unique: true
    t.index ["event_type"], name: "index_stripe_events_on_event_type"
    t.index ["tenant_id"], name: "index_stripe_events_on_tenant_id"
  end

  create_table "suppliers", force: :cascade do |t|
    t.string "name", null: false
    t.string "contact"
    t.text "notes"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_suppliers_on_deleted_at"
    t.index ["name"], name: "index_suppliers_on_name", unique: true, where: "(deleted_at IS NULL)"
  end

  create_table "variant_cost_prices", force: :cascade do |t|
    t.date "active_from", null: false
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.bigint "product_variant_id", null: false
    t.datetime "updated_at", null: false
    t.string "source", default: "manual", null: false
    t.bigint "purchase_id"
    t.integer "material_cost_cents"
    t.index ["product_variant_id", "active_from"], name: "idx_on_product_variant_id_active_from_f6d86da26b"
    t.index ["product_variant_id"], name: "index_variant_cost_prices_on_product_variant_id"
    t.index ["purchase_id"], name: "index_variant_cost_prices_on_purchase_id"
  end

  create_table "variant_group_restrictions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "group_id", null: false
    t.bigint "product_variant_id", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id"], name: "index_variant_group_restrictions_on_group_id"
    t.index ["product_variant_id", "group_id"], name: "idx_variant_group_restrictions_unique", unique: true
    t.index ["product_variant_id"], name: "index_variant_group_restrictions_on_product_variant_id"
  end

  create_table "variant_ingredients", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "ingredient_id", null: false
    t.bigint "product_variant_id", null: false
    t.decimal "quantity", precision: 10, scale: 2, null: false
    t.datetime "updated_at", null: false
    t.index ["ingredient_id"], name: "index_variant_ingredients_on_ingredient_id"
    t.index ["product_variant_id", "ingredient_id"], name: "index_variant_ingredients_on_variant_and_ingredient", unique: true
    t.index ["product_variant_id"], name: "index_variant_ingredients_on_product_variant_id"
  end

  create_table "wallet_transactions", force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.text "description"
    t.bigint "order_id"
    t.string "stripe_payment_intent_id"
    t.integer "transaction_type", null: false
    t.datetime "updated_at", null: false
    t.bigint "wallet_id", null: false
    t.index ["created_at"], name: "index_wallet_transactions_on_created_at"
    t.index ["order_id"], name: "index_wallet_transactions_on_order_id"
    t.index ["stripe_payment_intent_id"], name: "index_wallet_transactions_on_stripe_payment_intent_id", unique: true, where: "(stripe_payment_intent_id IS NOT NULL)"
    t.index ["wallet_id"], name: "index_wallet_transactions_on_wallet_id"
  end

  create_table "wallets", force: :cascade do |t|
    t.integer "balance_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.integer "low_balance_threshold_cents", default: 1000, null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_wallets_on_customer_id", unique: true
  end

  create_table "workshop_artisans", force: :cascade do |t|
    t.bigint "artisan_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "workshop_id", null: false
    t.index ["artisan_id"], name: "index_workshop_artisans_on_artisan_id"
    t.index ["workshop_id", "artisan_id"], name: "index_workshop_artisans_on_workshop_id_and_artisan_id", unique: true
    t.index ["workshop_id"], name: "index_workshop_artisans_on_workshop_id"
  end

  create_table "workshops", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.date "held_on", null: false
    t.text "notes"
    t.integer "revenue_cents", default: 0, null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["held_on"], name: "index_workshops_on_held_on"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "artisan_revenue_shares", "artisans"
  add_foreign_key "bake_day_artisans", "artisans"
  add_foreign_key "bake_day_artisans", "bake_days"
  add_foreign_key "bake_day_pickup_locations", "bake_days"
  add_foreign_key "bake_day_pickup_locations", "pickup_locations"
  add_foreign_key "bake_day_sales_locations", "bake_days"
  add_foreign_key "bake_day_sales_locations", "sales_locations"
  add_foreign_key "batches", "bake_days"
  add_foreign_key "customer_groups", "customers"
  add_foreign_key "customer_groups", "groups"
  add_foreign_key "email_messages", "party_requests"
  add_foreign_key "flour_prices", "flours"
  add_foreign_key "flour_prices", "purchase_items"
  add_foreign_key "flours", "flours", column: "price_flour_id"
  add_foreign_key "group_product_discounts", "groups"
  add_foreign_key "group_product_discounts", "product_variants"
  add_foreign_key "group_product_discounts", "products"
  add_foreign_key "ingredient_prices", "ingredients"
  add_foreign_key "ingredient_prices", "purchase_items"
  add_foreign_key "invoice_orders", "invoices"
  add_foreign_key "invoice_orders", "orders"
  add_foreign_key "invoices", "customers"
  add_foreign_key "order_issue_items", "order_issues"
  add_foreign_key "order_issue_items", "order_items"
  add_foreign_key "order_issues", "customers"
  add_foreign_key "order_issues", "orders"
  add_foreign_key "order_items", "batches"
  add_foreign_key "order_items", "orders"
  add_foreign_key "order_items", "product_variants"
  add_foreign_key "orders", "bake_days"
  add_foreign_key "orders", "customers"
  add_foreign_key "orders", "party_events"
  add_foreign_key "orders", "pickup_locations"
  add_foreign_key "partial_refund_items", "order_items"
  add_foreign_key "partial_refund_items", "partial_refunds"
  add_foreign_key "partial_refunds", "order_issues"
  add_foreign_key "partial_refunds", "orders"
  add_foreign_key "partial_refunds", "wallet_transactions"
  add_foreign_key "party_events", "batches", column: "bread_batch_id", on_delete: :nullify
  add_foreign_key "party_participants", "party_events"
  add_foreign_key "party_request_items", "party_requests"
  add_foreign_key "party_request_items", "product_variants"
  add_foreign_key "party_requests", "customers"
  add_foreign_key "party_requests", "orders"
  add_foreign_key "payments", "orders"
  add_foreign_key "product_availabilities", "product_variants"
  add_foreign_key "product_flours", "flours"
  add_foreign_key "product_flours", "products"
  add_foreign_key "product_images", "product_variants"
  add_foreign_key "product_images", "products"
  add_foreign_key "product_pickup_location_exclusions", "pickup_locations"
  add_foreign_key "product_pickup_location_exclusions", "products"
  add_foreign_key "product_variants", "mold_types"
  add_foreign_key "product_variants", "products"
  add_foreign_key "production_settings", "product_variants", column: "camembert_bread_variant_id"
  add_foreign_key "purchase_items", "purchases"
  add_foreign_key "purchases", "suppliers"
  add_foreign_key "revenue_partnership_memberships", "artisans"
  add_foreign_key "revenue_partnership_memberships", "revenue_partnerships"
  add_foreign_key "sales_location_costs", "sales_locations"
  add_foreign_key "sms_messages", "customers"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "variant_cost_prices", "product_variants"
  add_foreign_key "variant_cost_prices", "purchases"
  add_foreign_key "variant_group_restrictions", "groups"
  add_foreign_key "variant_group_restrictions", "product_variants"
  add_foreign_key "variant_ingredients", "ingredients"
  add_foreign_key "variant_ingredients", "product_variants"
  add_foreign_key "wallet_transactions", "orders"
  add_foreign_key "wallet_transactions", "wallets"
  add_foreign_key "wallets", "customers"
  add_foreign_key "workshop_artisans", "artisans"
  add_foreign_key "workshop_artisans", "workshops"
end
