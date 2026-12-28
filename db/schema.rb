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

ActiveRecord::Schema[8.1].define(version: 2026_12_28_130000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_admin_comments", id: :serial, force: :cascade do |t|
    t.integer "author_id"
    t.string "author_type"
    t.text "body"
    t.datetime "created_at", precision: nil
    t.string "namespace"
    t.string "resource_id", null: false
    t.string "resource_type", null: false
    t.datetime "updated_at", precision: nil
    t.index ["author_type", "author_id"], name: "index_active_admin_comments_on_author_type_and_author_id"
    t.index ["namespace"], name: "index_active_admin_comments_on_namespace"
    t.index ["resource_type", "resource_id"], name: "index_active_admin_comments_on_resource_type_and_resource_id"
  end

  create_table "admin_users", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.datetime "current_sign_in_at", precision: nil
    t.string "current_sign_in_ip"
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.datetime "last_sign_in_at", precision: nil
    t.string "last_sign_in_ip"
    t.string "provider"
    t.datetime "remember_created_at", precision: nil
    t.datetime "reset_password_sent_at", precision: nil
    t.string "reset_password_token"
    t.integer "sign_in_count", default: 0
    t.string "uid"
    t.datetime "updated_at", precision: nil
    t.index ["email"], name: "index_admin_users_on_email", unique: true
    t.index ["provider", "uid"], name: "index_admin_users_on_provider_and_uid", unique: true
    t.index ["reset_password_token"], name: "index_admin_users_on_reset_password_token", unique: true
  end

  create_table "api_keys", id: :serial, force: :cascade do |t|
    t.string "key"
    t.string "description"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "conferences", id: :serial, force: :cascade do |t|
    t.string "acronym"
    t.string "aspect_ratio"
    t.string "conference_type"
    t.datetime "created_at", precision: nil
    t.text "custom_css"
    t.text "description"
    t.integer "downloaded_events_count", default: 0, null: false
    t.datetime "ends_at"
    t.datetime "event_last_released_at", precision: nil
    t.string "global_event_notes"
    t.string "images_path"
    t.string "languages", default: [], array: true
    t.string "link"
    t.string "logo"
    t.jsonb "metadata", default: {}
    t.integer "parent_id"
    t.string "recordings_path"
    t.string "schedule_state", default: "not_present", null: false
    t.string "schedule_url"
    t.text "schedule_xml"
    t.string "slug", default: ""
    t.datetime "starts_at"
    t.jsonb "streaming", default: {}
    t.string "title"
    t.datetime "updated_at", precision: nil
    t.string "speakers_json_url"
    t.text "speakers_json"
    t.index ["acronym"], name: "index_conferences_on_acronym"
    t.index ["parent_id"], name: "index_conferences_on_parent_id"
    t.index ["streaming"], name: "index_conferences_on_streaming", using: :gin
  end

  create_table "conferences_organizers", id: false, force: :cascade do |t|
    t.bigint "conference_id", null: false
    t.bigint "organisation_id", null: false
    t.index ["conference_id"], name: "index_conferences_organizers_on_conference_id"
    t.index ["organisation_id"], name: "index_conferences_organizers_on_organisation_id"
  end

  create_table "event_view_counts", force: :cascade do |t|
    t.datetime "last_updated_at", precision: nil
  end

  create_table "events", id: :serial, force: :cascade do |t|
    t.integer "conference_id"
    t.datetime "created_at", precision: nil
    t.datetime "date", precision: nil
    t.text "description"
    t.string "doi"
    t.integer "downloaded_recordings_count", default: 0
    t.integer "duration", default: 0
    t.string "guid"
    t.string "link"
    t.jsonb "metadata", default: {}
    t.string "notes"
    t.string "original_language"
    t.text "persons"
    t.string "poster_filename"
    t.boolean "promoted"
    t.datetime "release_date", precision: nil
    t.string "slug"
    t.string "state", default: "new", null: false
    t.string "subtitle"
    t.string "tags", default: [], null: false, array: true
    t.text "tags_yaml"
    t.string "thumb_filename"
    t.string "thumbnails_filename", default: ""
    t.string "timeline_filename", default: ""
    t.string "title"
    t.datetime "updated_at", precision: nil
    t.integer "view_count", default: 0
    t.jsonb "schedule", default: {}
    t.index ["conference_id"], name: "index_events_on_conference_id"
    t.index ["guid"], name: "index_events_on_guid"
    t.index ["metadata"], name: "index_events_on_metadata", using: :gin
    t.index ["release_date"], name: "index_events_on_release_date"
    t.index ["slug", "id"], name: "index_events_on_slug_and_id"
    t.index ["slug"], name: "index_events_on_slug"
    t.index ["state"], name: "index_events_on_state"
    t.index ["title"], name: "index_events_on_title"
  end

  create_table "fediverse_instances", force: :cascade do |t|
    t.string "host", null: false
    t.string "client_id", null: false
    t.string "client_secret", null: false
    t.string "redirect_uri", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["host"], name: "index_fediverse_instances_on_host", unique: true
  end

  create_table "links", force: :cascade do |t|
    t.string "linkable_type", null: false
    t.bigint "linkable_id", null: false
    t.string "url", null: false
    t.string "name"
    t.string "link_type"
    t.string "service"
    t.integer "order"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["linkable_type", "linkable_id", "url"], name: "index_links_on_linkable_type_and_linkable_id_and_url", unique: true
    t.index ["linkable_type", "linkable_id"], name: "index_links_on_linkable"
  end

  create_table "login_tokens", force: :cascade do |t|
    t.string "digest", null: false
    t.string "email", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["digest"], name: "index_login_tokens_on_digest", unique: true
    t.index ["email"], name: "index_login_tokens_on_email"
  end

  create_table "news", id: :serial, force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", precision: nil
    t.date "date"
    t.string "title"
    t.datetime "updated_at", precision: nil
  end

  create_table "organisations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.date "inception_date"
    t.jsonb "metadata", default: {}, null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.string "url"
    t.string "wikidata_id"
    t.index ["name"], name: "index_organisations_on_name", unique: true
    t.index ["slug"], name: "index_organisations_on_slug", unique: true
    t.index ["wikidata_id"], name: "index_organisations_on_wikidata_id", unique: true, where: "(wikidata_id IS NOT NULL)"
  end

  create_table "participations", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "person_id", null: false
    t.integer "role", default: 0, null: false
    t.integer "order"
    t.string "url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id", "order"], name: "index_participations_on_event_id_and_order"
    t.index ["event_id", "person_id"], name: "index_participations_on_event_id_and_person_id", unique: true
    t.index ["event_id"], name: "index_participations_on_event_id"
    t.index ["person_id"], name: "index_participations_on_person_id"
  end

  create_table "people", force: :cascade do |t|
    t.string "name", null: false
    t.string "public_name"
    t.string "email"
    t.string "avatar_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.string "uuid"
    t.index ["name"], name: "index_people_on_name"
    t.index ["public_name"], name: "index_people_on_public_name"
    t.index ["uuid"], name: "index_people_on_uuid", unique: true
  end

  create_table "person_accesses", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "person_id", null: false
    t.string "state", default: "pending", null: false
    t.string "granted_via"
    t.text "message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["person_id"], name: "index_person_accesses_on_person_id"
    t.index ["state"], name: "index_person_accesses_on_state"
    t.index ["user_id", "person_id"], name: "index_person_accesses_on_user_id_and_person_id", unique: true
    t.index ["user_id"], name: "index_person_accesses_on_user_id"
  end

  create_table "person_identifiers", force: :cascade do |t|
    t.bigint "person_id", null: false
    t.string "guid", null: false
    t.string "source"
    t.string "origin"
    t.integer "order"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["guid", "source"], name: "index_person_identifiers_on_guid_and_source", unique: true
    t.index ["guid"], name: "index_person_identifiers_on_guid"
    t.index ["person_id"], name: "index_person_identifiers_on_person_id"
  end

  create_table "recording_views", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.string "identifier", default: ""
    t.integer "recording_id"
    t.datetime "updated_at", precision: nil
    t.string "user_agent", default: ""
    t.index ["recording_id"], name: "index_recording_views_on_recording_id"
  end

  create_table "recordings", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.integer "event_id"
    t.string "filename"
    t.string "folder"
    t.integer "height"
    t.boolean "high_quality", default: true, null: false
    t.boolean "html5", default: false, null: false
    t.string "language", default: "eng"
    t.integer "length", comment: "duration in seconds"
    t.string "mime_type"
    t.bigint "size", comment: "file size in bytes"
    t.string "state", limit: 255, default: "new", null: false
    t.boolean "translated", default: false, null: false
    t.datetime "updated_at", precision: nil
    t.integer "width"
    t.index ["event_id"], name: "index_recordings_on_event_id"
    t.index ["filename"], name: "index_recordings_on_filename"
    t.index ["mime_type"], name: "index_recordings_on_mime_type"
  end

  create_table "site_settings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "live_banner_url"
    t.string "logo_alt"
    t.string "logo_url"
    t.string "promoted_banner_url"
    t.datetime "updated_at", null: false
  end

  create_table "user_identities", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false, comment: "fediverse: username@host of the server that confirmed it, email: address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_user_identities_on_provider_and_uid", unique: true
    t.index ["user_id"], name: "index_user_identities_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name"
    t.datetime "last_login_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "web_feeds", force: :cascade do |t|
    t.string "key"
    t.string "kind"
    t.datetime "last_build", precision: nil
    t.text "content"
    t.index ["key", "kind"], name: "index_web_feeds_on_key_and_kind", unique: true
  end

  add_foreign_key "conferences", "conferences", column: "parent_id", on_delete: :nullify
  add_foreign_key "participations", "events"
  add_foreign_key "participations", "people"
  add_foreign_key "person_accesses", "people", on_delete: :cascade
  add_foreign_key "person_accesses", "users", on_delete: :cascade
  add_foreign_key "person_identifiers", "people"
  add_foreign_key "user_identities", "users", on_delete: :cascade
end
