class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name
      t.datetime :last_login_at
      t.timestamps
    end

    create_table :user_identities do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :provider, null: false
      t.string :uid, null: false, comment: 'fediverse: username@host of the server that confirmed it, email: address'
      t.timestamps
      t.index [:provider, :uid], unique: true
    end

    create_table :person_accesses do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :person, null: false, foreign_key: { on_delete: :cascade }
      t.string :state, null: false, default: 'pending'
      t.string :granted_via
      t.text :message
      t.timestamps
      t.index [:user_id, :person_id], unique: true
      t.index :state
    end

    create_table :login_tokens do |t|
      t.string :digest, null: false, index: { unique: true }
      t.string :email, null: false, index: true
      t.datetime :expires_at, null: false
      t.timestamps
    end

    create_table :fediverse_instances do |t|
      t.string :host, null: false, index: { unique: true }
      t.string :client_id, null: false
      t.string :client_secret, null: false
      t.string :redirect_uri, null: false
      t.timestamps
    end
  end
end
