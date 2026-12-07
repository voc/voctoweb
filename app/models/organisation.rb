class Organisation < ApplicationRecord
  has_and_belongs_to_many :conferences, join_table: 'conferences_organizers'

  normalizes :wikidata_id, with: ->(id) { id.strip.presence }

  before_validation { self.slug = name.parameterize if slug.blank? && name.present? }

  validates :name, presence: true, uniqueness: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9-]+\z/ }
  validates :wikidata_id, uniqueness: true, allow_nil: true

  # keep this in sync with filters in app/admin/organisation.rb
  def self.ransackable_attributes(*)
    %w[name slug wikidata_id inception_date]
  end
end
