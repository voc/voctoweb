class CreateExternalVideos < ActiveRecord::Migration[8.1]
  def change
    create_table :external_video_hosts do |t|
      t.string :host, null: false, index: { unique: true }
      t.boolean :enabled, null: false, default: true
      t.string :privacy_url
      t.string :data_recipients, comment: 'other parties the browser talks to, e.g. a CDN or mirrors'
      t.timestamps
    end

    create_table :external_videos do |t|
      t.references :event, null: false, foreign_key: { on_delete: :cascade }
      t.string :provider, null: false
      t.string :url, null: false, comment: 'page or file a visitor can open directly'
      t.string :embed_url
      t.string :remote_id, comment: 'video UUID at the provider'
      t.jsonb :files, null: false, default: [], comment: '[{url, mime_type, label}], for provider "file"'
      t.string :language
      t.integer :duration
      t.string :license
      t.integer :position, null: false, default: 0
      t.integer :failed_checks, null: false, default: 0
      t.datetime :checked_at
      t.string :preview_digest
      t.timestamps
      t.index [:event_id, :url], unique: true
      t.index :remote_id
    end

    # Kept out of external_videos, so listing videos never loads image data
    create_table :external_video_previews do |t|
      t.references :external_video, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :content_type, null: false
      t.binary :data, null: false
      t.timestamps
    end
  end
end
