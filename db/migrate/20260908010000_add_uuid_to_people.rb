class AddUuidToPeople < ActiveRecord::Migration[7.2]
  # Seed uuid from each person's current highest-priority person_identifier (the
  # same one Person#main_identifier picks), so reordering identifiers later
  # can't shift the value already handed out as this person's uuid. Falls back
  # to a fresh uuid when there's no identifier, or its guid collides with
  # another person's (person_identifiers only guarantee uniqueness per source,
  # not globally).
  def up
    add_column :people, :uuid, :string

    Person.reset_column_information
    PersonIdentifier.reset_column_information

    used = Set.new
    Person.includes(:person_identifiers).in_batches.each_record do |person|
      main = person.person_identifiers.min_by { |pi| [pi.order || Float::INFINITY, pi.source.to_s, pi.guid.to_s] }
      value = main&.guid.presence
      value = nil if value && used.include?(value)
      value ||= SecureRandom.uuid
      value = SecureRandom.uuid while used.include?(value)
      used << value
      person.update_column(:uuid, value)
    end

    add_index :people, :uuid, unique: true
  end

  def down
    remove_index :people, :uuid
    remove_column :people, :uuid
  end
end
