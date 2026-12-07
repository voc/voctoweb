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

ActiveRecord::Schema[7.2].define(version: 2026_09_08_010000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "active_admin_comments", id: :serial, force: :cascade do |t|
    t.string "namespace"
    t.text "body"
    t.string "resource_id", null: false
    t.string "resource_type", null: false
    t.string "author_type"
    t.integer "author_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["author_type", "author_id"], name: "index_active_admin_comments_on_author_type_and_author_id"
    t.index ["namespace"], name: "index_active_admin_comments_on_namespace"
    t.index ["resource_type", "resource_id"], name: "index_active_admin_comments_on_resource_type_and_resource_id"
  end

  create_table "admin_users", id: :serial, force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at", precision: nil
    t.datetime "remember_created_at", precision: nil
    t.integer "sign_in_count", default: 0
    t.datetime "current_sign_in_at", precision: nil
    t.datetime "last_sign_in_at", precision: nil
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "provider"
    t.string "uid"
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
    t.string "recordings_path"
    t.string "images_path"
    t.string "slug", default: ""
    t.string "aspect_ratio"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "title"
    t.string "schedule_url"
    t.text "schedule_xml"
    t.string "schedule_state", default: "not_present", null: false
    t.string "logo"
    t.integer "downloaded_events_count", default: 0, null: false
    t.jsonb "metadata", default: {}
    t.datetime "event_last_released_at", precision: nil
    t.jsonb "streaming", default: {}
    t.text "description"
    t.string "link"
    t.text "custom_css"
    t.string "global_event_notes"
    t.index ["acronym"], name: "index_conferences_on_acronym"
    t.index ["streaming"], name: "index_conferences_on_streaming", using: :gin
  end

  create_table "event_view_counts", force: :cascade do |t|
    t.datetime "last_updated_at", precision: nil
  end

  create_table "events", id: :serial, force: :cascade do |t|
    t.string "guid"
    t.string "poster_filename"
    t.integer "conference_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "title"
    t.string "state", default: "new", null: false
    t.string "thumb_filename"
    t.datetime "date", precision: nil
    t.text "description"
    t.string "link"
    t.text "persons"
    t.string "slug"
    t.string "subtitle"
    t.text "tags_yaml"
    t.datetime "release_date", precision: nil
    t.boolean "promoted"
    t.integer "view_count", default: 0
    t.integer "duration", default: 0
    t.integer "downloaded_recordings_count", default: 0
    t.string "original_language"
    t.jsonb "metadata", default: {}
    t.string "timeline_filename", default: ""
    t.string "thumbnails_filename", default: ""
    t.string "doi"
    t.string "notes"
    t.string "tags", default: [], null: false, array: true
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

  create_table "news", id: :serial, force: :cascade do |t|
    t.string "title"
    t.text "body"
    t.date "date"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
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
    t.index ["name"], name: "index_people_on_name", unique: true
    t.index ["public_name"], name: "index_people_on_public_name"
    t.index ["uuid"], name: "index_people_on_uuid", unique: true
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
    t.integer "recording_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "user_agent", default: ""
    t.string "identifier", default: ""
    t.index ["recording_id"], name: "index_recording_views_on_recording_id"
  end

  create_table "recordings", id: :serial, force: :cascade do |t|
    t.bigint "size", comment: "file size in bytes"
    t.integer "length", comment: "duration in seconds"
    t.string "mime_type"
    t.integer "event_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "filename"
    t.string "folder"
    t.integer "width"
    t.integer "height"
    t.string "language", default: "eng"
    t.boolean "high_quality", default: true, null: false
    t.boolean "html5", default: false, null: false
    t.string "state", limit: 255, default: "new", null: false
    t.boolean "translated", default: false, null: false
    t.index ["event_id"], name: "index_recordings_on_event_id"
    t.index ["filename"], name: "index_recordings_on_filename"
    t.index ["mime_type"], name: "index_recordings_on_mime_type"
  end

  create_table "site_settings", force: :cascade do |t|
    t.string "promoted_banner_url"
    t.string "live_banner_url"
    t.string "logo_url"
    t.string "logo_alt"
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

  add_foreign_key "participations", "events"
  add_foreign_key "participations", "people"
  add_foreign_key "person_identifiers", "people"
end
