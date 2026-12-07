class Organisation < ApplicationRecord
  has_and_belongs_to_many :conferences, join_table: 'conferences_organizers'

  validates :name, presence: true, uniqueness: true

  # keep this in sync with filters in app/admin/organisation.rb
  def self.ransackable_attributes(*)
    %w[name wikidata_id inception_date]
  end
end
