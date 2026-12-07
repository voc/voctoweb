class AddParentToConferences < ActiveRecord::Migration[7.2]
  def change
    add_reference :conferences, :parent, type: :integer, index: true, foreign_key: { to_table: :conferences, on_delete: :nullify }
  end
end
