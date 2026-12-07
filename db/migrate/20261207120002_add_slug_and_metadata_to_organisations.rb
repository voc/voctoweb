class AddSlugAndMetadataToOrganisations < ActiveRecord::Migration[7.2]
  class MigrationOrganisation < ActiveRecord::Base
    self.table_name = 'organisations'
  end

  def up
    add_column :organisations, :slug, :string
    add_column :organisations, :metadata, :jsonb, default: {}, null: false

    MigrationOrganisation.reset_column_information
    MigrationOrganisation.find_each do |organisation|
      organisation.update_columns(slug: organisation.name.parameterize)
    end

    change_column_null :organisations, :slug, false
    add_index :organisations, :slug, unique: true
  end

  def down
    remove_index :organisations, :slug
    remove_column :organisations, :metadata
    remove_column :organisations, :slug
  end
end
