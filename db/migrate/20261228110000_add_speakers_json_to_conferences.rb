class AddSpeakersJsonToConferences < ActiveRecord::Migration[8.1]
  def change
    add_column :conferences, :speakers_json_url, :string
    add_column :conferences, :speakers_json, :text
  end
end
