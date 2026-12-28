# Different people share names, they are told apart by their identifiers
class AllowPeopleWithTheSameName < ActiveRecord::Migration[8.1]
  def change
    remove_index :people, :name, unique: true
    add_index :people, :name
  end
end
