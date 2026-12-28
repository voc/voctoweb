class AddCustomCssToSiteSettings < ActiveRecord::Migration[7.2]
  def change
    add_column :site_settings, :custom_css, :text
  end
end
