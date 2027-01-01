class AddLanguagesToEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :audio_languages, :string, array: true, default: [], null: false
    add_column :events, :subtitle_languages, :string, array: true, default: [], null: false
    add_index :events, :audio_languages, using: :gin
    add_index :events, :subtitle_languages, using: :gin
  end
end
