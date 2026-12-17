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

ActiveRecord::Schema[8.2].define(version: 2026_12_17_100000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_trgm"
  enable_extension "plpgsql"

  create_table "access_requests", id: :bigserial, force: :cascade do |t|
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "purpose", default: "login", null: false
    t.string "token_digest"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["expires_at"], name: "index_access_requests_on_expires_at"
    t.index ["token_digest"], name: "index_access_requests_on_token_digest", unique: true
    t.index ["user_id"], name: "index_access_requests_on_user_id"
  end

  create_table "account_tombstones", id: :bigserial, force: :cascade do |t|
    t.datetime "signed_up_at", null: false
    t.datetime "deleted_at", null: false
    t.string "reason", null: false
    t.string "plan"
    t.string "subdomain"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.jsonb "failed_checks"
    t.index ["deleted_at"], name: "index_account_tombstones_on_deleted_at"
    t.index ["user_id"], name: "index_account_tombstones_on_user_id"
  end

  create_table "action_mailbox_inbound_emails", id: :bigserial, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "message_checksum", null: false
    t.string "message_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["message_id", "message_checksum"], name: "index_action_mailbox_inbound_emails_uniqueness", unique: true
  end

  create_table "action_text_rich_texts", id: :bigserial, force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["body"], name: "index_action_text_rich_texts_on_body_trigram", opclass: :gin_trgm_ops, using: :gin
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", id: :bigserial, force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :bigserial, force: :cascade do |t|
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

  create_table "active_storage_variant_records", id: :bigserial, force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "blog_annuals", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.integer "year", null: false
    t.jsonb "stats", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blog_id", "year"], name: "index_blog_annuals_on_blog_id_and_year", unique: true
  end

  create_table "blog_exports", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.datetime "created_at", null: false
    t.integer "format", default: 0, null: false
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
  end

  create_table "blog_spotlight_exclusions", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blog_id"], name: "index_blog_spotlight_exclusions_on_blog_id", unique: true
  end

  create_table "blog_syndication_targets", force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.string "service", null: false
    t.string "uid", null: false
    t.string "handle", null: false
    t.text "secret", null: false
    t.boolean "automatic", default: true, null: false
    t.datetime "unauthorized_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blog_id", "service"], name: "index_blog_syndication_targets_on_blog_id_and_service", unique: true
  end

  create_table "blogs", id: :bigserial, force: :cascade do |t|
    t.boolean "allow_search_indexing", default: true, null: false
    t.string "analytics_id"
    t.string "analytics_service"
    t.string "api_key_digest"
    t.string "api_key_hint"
    t.datetime "created_at", null: false
    t.text "custom_css"
    t.string "custom_domain"
    t.string "custom_theme_accent_dark"
    t.string "custom_theme_accent_light"
    t.string "custom_theme_bg_dark"
    t.string "custom_theme_bg_light"
    t.string "custom_theme_text_dark"
    t.string "custom_theme_text_light"
    t.string "delivery_email"
    t.datetime "discarded_at"
    t.integer "email_delivery_mode", default: 0, null: false
    t.boolean "email_subscriptions_enabled", default: true, null: false
    t.string "fediverse_author_attribution"
    t.string "font", default: "sans", null: false
    t.string "google_site_verification"
    t.bigint "home_page_id"
    t.integer "layout", default: 0, null: false
    t.string "locale", default: "en", null: false
    t.boolean "reply_by_email", default: false, null: false
    t.string "seo_title"
    t.boolean "show_branding", default: true, null: false
    t.boolean "show_metrics", default: true, null: false
    t.boolean "show_subscription_in_footer", default: true, null: false
    t.boolean "show_subscription_in_header", default: true, null: false
    t.boolean "show_upvotes", default: true, null: false
    t.string "subdomain", null: false
    t.string "theme", default: "base", null: false
    t.string "title"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "width", default: "standard", null: false
    t.text "custom_footer_html"
    t.boolean "external_links_in_new_tab", default: false, null: false
    t.text "custom_robots_txt"
    t.boolean "comments_enabled", default: false, null: false
    t.text "custom_head_html"
    t.text "custom_body_html"
    t.boolean "custom_code_enabled", default: true, null: false
    t.string "password_digest"
    t.string "post_url_format", default: "flat", null: false
    t.string "post_url_prefix"
    t.datetime "reviewed_at"
    t.string "date_format"
    t.bigint "theme_template_id"
    t.integer "theme_template_version"
    t.boolean "show_post_navigation", default: false, null: false
    t.string "subscription_description"
    t.index ["api_key_digest"], name: "index_blogs_on_api_key_digest", unique: true
    t.index ["custom_domain"], name: "index_blogs_on_custom_domain", unique: true, where: "(custom_domain IS NOT NULL)"
    t.index ["home_page_id"], name: "index_blogs_on_home_page_id"
    t.index ["reviewed_at"], name: "index_blogs_on_reviewed_at"
    t.index ["subdomain"], name: "index_blogs_on_subdomain", unique: true
    t.index ["theme_template_id"], name: "index_blogs_on_theme_template_id"
    t.index ["user_id"], name: "index_blogs_on_user_id"
  end

  create_table "cancellations", id: :bigserial, force: :cascade do |t|
    t.bigint "user_id"
    t.string "kind", null: false
    t.string "reason", null: false
    t.text "feedback"
    t.string "plan"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_cancellations_on_user_id"
  end

  create_table "contact_messages", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.text "message", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["blog_id"], name: "index_contact_messages_on_blog_id"
  end

  create_table "content_moderations", id: :bigserial, force: :cascade do |t|
    t.jsonb "category_scores", default: {}, null: false
    t.datetime "created_at", null: false
    t.string "fingerprint"
    t.jsonb "flags", default: {}, null: false
    t.string "model_version"
    t.datetime "moderated_at"
    t.bigint "post_id", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["post_id"], name: "index_content_moderations_on_post_id", unique: true
    t.index ["status"], name: "index_content_moderations_on_status"
  end

  create_table "custom_domain_changes", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.datetime "created_at", null: false
    t.string "custom_domain"
    t.datetime "updated_at", null: false
    t.index ["blog_id"], name: "index_custom_domain_changes_on_blog_id"
  end

  create_table "digest_posts", id: :bigserial, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "post_digest_id", null: false
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.index ["post_digest_id"], name: "index_digest_posts_on_post_digest_id"
    t.index ["post_id"], name: "index_digest_posts_on_post_id"
  end

  create_table "email_change_requests", id: :bigserial, force: :cascade do |t|
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "new_email", null: false
    t.string "token_digest"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["expires_at"], name: "index_email_change_requests_on_expires_at"
    t.index ["token_digest"], name: "index_email_change_requests_on_token_digest", unique: true
    t.index ["user_id"], name: "index_email_change_requests_on_user_id"
  end

  create_table "email_subscribers", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.datetime "confirmed_at"
    t.string "country"
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.index ["blog_id", "email"], name: "index_email_subscribers_on_blog_id_and_email", unique: true
    t.index ["token"], name: "index_email_subscribers_on_token", unique: true
  end

  create_table "mcp_connections", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.text "client_id", null: false
    t.string "client_name", null: false
    t.string "redirect_uri", null: false
    t.string "code_digest"
    t.string "code_challenge"
    t.datetime "code_expires_at"
    t.string "token_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blog_id"], name: "index_mcp_connections_on_blog_id"
    t.index ["code_digest"], name: "index_mcp_connections_on_code_digest", unique: true
    t.index ["token_digest"], name: "index_mcp_connections_on_token_digest", unique: true
  end

  create_table "navigation_items", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.datetime "created_at", null: false
    t.string "label"
    t.string "platform"
    t.integer "position", default: 0, null: false
    t.bigint "post_id"
    t.string "type", null: false
    t.datetime "updated_at", null: false
    t.string "url"
    t.text "icon_svg"
    t.boolean "show_label", default: true, null: false
    t.index ["blog_id", "position"], name: "index_navigation_items_on_blog_id_and_position"
    t.index ["post_id"], name: "index_navigation_items_on_post_id"
  end

  create_table "paddle_events", id: :bigserial, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.jsonb "payload"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_paddle_events_on_user_id"
  end

  create_table "page_views", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.string "country", limit: 2
    t.datetime "created_at", null: false
    t.boolean "is_unique", default: false, null: false
    t.string "path"
    t.bigint "post_id"
    t.text "query_string"
    t.text "referrer"
    t.string "referrer_domain"
    t.datetime "updated_at", null: false
    t.text "user_agent"
    t.datetime "viewed_at", null: false
    t.string "visitor_hash", null: false
    t.index ["blog_id", "referrer_domain", "viewed_at"], name: "index_page_views_on_blog_referrer_domain_viewed_at"
    t.index ["blog_id", "viewed_at"], name: "index_page_views_on_blog_id_and_viewed_at"
    t.index ["post_id"], name: "index_page_views_on_post_id"
    t.index ["viewed_at"], name: "index_page_views_on_viewed_at"
    t.index ["visitor_hash", "post_id", "viewed_at"], name: "index_page_views_on_visitor_hash_and_post_id_and_viewed_at"
  end

  create_table "post_comments", id: :bigserial, force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "parent_id"
    t.string "name", null: false
    t.string "link"
    t.text "message", null: false
    t.datetime "approved_at"
    t.boolean "author", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_post_comments_on_pending_created_at", where: "(approved_at IS NULL)"
    t.index ["parent_id"], name: "index_post_comments_on_author_reply_parent_id", unique: true, where: "author"
    t.index ["parent_id"], name: "index_post_comments_on_parent_id"
    t.index ["post_id", "approved_at"], name: "index_post_comments_on_post_id_and_approved_at"
  end

  create_table "post_digest_deliveries", id: :bigserial, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "delivered_at"
    t.bigint "email_subscriber_id", null: false
    t.bigint "post_digest_id", null: false
    t.datetime "updated_at", null: false
    t.index ["email_subscriber_id"], name: "index_post_digest_deliveries_on_email_subscriber_id"
    t.index ["post_digest_id"], name: "index_post_digest_deliveries_on_post_digest_id"
  end

  create_table "post_digests", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.datetime "created_at", null: false
    t.datetime "delivered_at"
    t.integer "kind", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["blog_id"], name: "index_post_digests_on_blog_id"
  end

  create_table "post_replies", id: :bigserial, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.text "message", null: false
    t.string "name", null: false
    t.bigint "post_id", null: false
    t.string "subject", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id"], name: "index_post_replies_on_post_id"
  end

  create_table "post_syndications", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "target_id"
    t.string "service", null: false
    t.string "url"
    t.string "error"
    t.datetime "due_at", null: false
    t.datetime "delivered_at"
    t.datetime "cancelled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "service"], name: "index_post_syndications_on_post_id_and_service", unique: true
    t.index ["target_id"], name: "index_post_syndications_on_target_id"
  end

  create_table "posts", id: :bigserial, force: :cascade do |t|
    t.bigint "blog_id", null: false
    t.string "canonical_url"
    t.datetime "created_at", null: false
    t.datetime "discarded_at"
    t.boolean "hidden", default: false, null: false
    t.boolean "is_page", default: false, null: false
    t.string "locale"
    t.boolean "open_graph_image_suppressed", default: false, null: false
    t.datetime "published_at"
    t.string "slug"
    t.integer "source", default: 0, null: false
    t.integer "status", default: 1, null: false
    t.string "tag_list", default: [], array: true
    t.text "text_summary"
    t.string "title"
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.integer "upvotes_count", default: 0, null: false
    t.integer "comments_count", default: 0, null: false
    t.datetime "comments_closed_at"
    t.string "link_url"
    t.tsvector "search_vector"
    t.index ["blog_id", "is_page"], name: "index_posts_on_blog_id_and_is_page"
    t.index ["blog_id", "slug"], name: "index_posts_on_blog_id_and_slug", unique: true
    t.index ["blog_id", "status", "published_at"], name: "index_posts_published_lookup", order: { published_at: :desc }, where: "(status = 1)"
    t.index ["blog_id", "status"], name: "index_posts_search_filter", where: "(status = ANY (ARRAY[0, 1]))"
    t.index ["blog_id"], name: "index_posts_on_blog_id_published_count_only", where: "((is_page = false) AND (status = 1))"
    t.index ["discarded_at"], name: "index_posts_on_discarded_at"
    t.index ["hidden"], name: "index_posts_on_hidden"
    t.index ["is_page"], name: "index_posts_on_is_page"
    t.index ["locale"], name: "index_posts_on_locale"
    t.index ["published_at"], name: "index_posts_on_published_at"
    t.index ["status"], name: "index_posts_on_status"
    t.index ["tag_list"], name: "index_posts_on_tag_list", using: :gin
    t.index ["title"], name: "index_posts_on_title_trigram", opclass: :gin_trgm_ops, using: :gin
    t.index ["token"], name: "index_posts_on_token", unique: true
  end

  create_table "rollups", id: :bigserial, force: :cascade do |t|
    t.jsonb "dimensions", default: {}, null: false
    t.string "interval", null: false
    t.string "name", null: false
    t.datetime "time", null: false
    t.float "value"
    t.index ["name", "interval", "time", "dimensions"], name: "index_rollups_on_name_and_interval_and_time_and_dimensions", unique: true
  end

  create_table "sender_email_addresses", id: :bigserial, force: :cascade do |t|
    t.datetime "accepted_at"
    t.bigint "blog_id", null: false
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.datetime "expires_at"
    t.string "token_digest"
    t.datetime "updated_at", null: false
    t.index ["blog_id", "email"], name: "index_sender_email_addresses_on_blog_id_and_email", unique: true
    t.index ["expires_at"], name: "index_sender_email_addresses_on_expires_at"
    t.index ["token_digest"], name: "index_sender_email_addresses_on_token_digest", unique: true
  end

  create_table "subscription_renewal_reminders", id: :bigserial, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "period", null: false
    t.datetime "sent_at", null: false
    t.bigint "subscription_id", null: false
    t.datetime "updated_at", null: false
    t.index ["subscription_id", "period"], name: "idx_on_subscription_id_period_ee77f6799e", unique: true
  end

  create_table "subscriptions", id: :bigserial, force: :cascade do |t|
    t.datetime "cancelled_at"
    t.datetime "created_at", null: false
    t.datetime "next_billed_at"
    t.string "paddle_customer_id"
    t.string "paddle_price_id"
    t.string "paddle_subscription_id"
    t.string "plan", null: false
    t.integer "unit_price"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "paddle_status"
    t.index ["user_id"], name: "index_subscriptions_on_user_id"
  end

  create_table "theme_templates", id: :bigserial, force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "author_name"
    t.string "author_url"
    t.datetime "created_at", null: false
    t.string "custom_theme_accent_dark"
    t.string "custom_theme_accent_light"
    t.string "custom_theme_bg_dark"
    t.string "custom_theme_bg_light"
    t.string "custom_theme_text_dark"
    t.string "custom_theme_text_light"
    t.text "description"
    t.string "font"
    t.integer "layout"
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.string "theme"
    t.datetime "updated_at", null: false
    t.string "width"
    t.string "slug", null: false
    t.integer "version", default: 1, null: false
    t.index ["active"], name: "index_theme_templates_on_active"
    t.index ["position"], name: "index_theme_templates_on_position"
    t.index ["slug"], name: "index_theme_templates_on_slug", unique: true
  end

  create_table "upvotes", id: :bigserial, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hash_id", null: false
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "hash_id"], name: "index_upvotes_on_post_id_and_hash_id", unique: true
  end

  create_table "user_marketing_emails", id: :bigserial, force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "kind", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "kind"], name: "index_user_marketing_emails_on_user_id_and_kind", unique: true
  end

  create_table "user_screenings", id: :bigserial, force: :cascade do |t|
    t.bigint "user_id", null: false
    t.jsonb "failed_checks", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_user_screenings_on_user_id", unique: true
  end

  create_table "users", id: :bigserial, force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "discarded_at"
    t.string "email", null: false
    t.boolean "marketing_consent", default: false, null: false
    t.string "onboarding_state", default: "account_created", null: false
    t.string "password_digest"
    t.string "timezone", default: "UTC", null: false
    t.date "trial_ends_at"
    t.datetime "updated_at", null: false
    t.boolean "verified", default: false, null: false
    t.string "signup_referrer"
    t.string "signup_source_note", limit: 500
    t.string "features", default: [], null: false, array: true
    t.datetime "blank_blog_warned_at"
    t.index ["discarded_at"], name: "index_users_on_discarded_at"
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "access_requests", "users"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "blog_annuals", "blogs", on_delete: :cascade
  add_foreign_key "blog_exports", "blogs"
  add_foreign_key "blog_spotlight_exclusions", "blogs"
  add_foreign_key "blog_syndication_targets", "blogs", on_delete: :cascade
  add_foreign_key "blogs", "posts", column: "home_page_id", on_delete: :nullify
  add_foreign_key "blogs", "theme_templates"
  add_foreign_key "blogs", "users"
  add_foreign_key "contact_messages", "blogs"
  add_foreign_key "content_moderations", "posts"
  add_foreign_key "custom_domain_changes", "blogs"
  add_foreign_key "digest_posts", "post_digests"
  add_foreign_key "digest_posts", "posts"
  add_foreign_key "email_change_requests", "users"
  add_foreign_key "email_subscribers", "blogs"
  add_foreign_key "mcp_connections", "blogs"
  add_foreign_key "navigation_items", "blogs"
  add_foreign_key "navigation_items", "posts"
  add_foreign_key "paddle_events", "users"
  add_foreign_key "page_views", "blogs"
  add_foreign_key "page_views", "posts"
  add_foreign_key "post_comments", "post_comments", column: "parent_id"
  add_foreign_key "post_comments", "posts"
  add_foreign_key "post_digest_deliveries", "email_subscribers"
  add_foreign_key "post_digest_deliveries", "post_digests"
  add_foreign_key "post_digests", "blogs"
  add_foreign_key "post_replies", "posts"
  add_foreign_key "post_syndications", "blog_syndication_targets", column: "target_id", on_delete: :nullify
  add_foreign_key "post_syndications", "posts", on_delete: :cascade
  add_foreign_key "posts", "blogs"
  add_foreign_key "sender_email_addresses", "blogs"
  add_foreign_key "subscription_renewal_reminders", "subscriptions"
  add_foreign_key "subscriptions", "users"
  add_foreign_key "upvotes", "posts"
  add_foreign_key "user_marketing_emails", "users"
  add_foreign_key "user_screenings", "users"
end
