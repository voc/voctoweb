class AddGlobalConferenceThemeToSiteSettings < ActiveRecord::Migration[7.2]
  def change
    add_reference :site_settings, :global_conference_theme, type: :integer, index: true, foreign_key: { to_table: :conferences, on_delete: :nullify }
  end
end
