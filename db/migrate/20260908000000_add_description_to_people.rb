class AddDescriptionToPeople < ActiveRecord::Migration[7.2]
  def change
    add_column :people, :description, :text unless column_exists?(:people, :description)
  end
end
