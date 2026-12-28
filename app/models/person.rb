# frozen_string_literal: true

# Person model to represent speakers, authors, and other contributors
class Person < ApplicationRecord
  validates :name, presence: true
  validates :uuid, uniqueness: true

  after_initialize :generate_uuid

  has_many :participations, dependent: :destroy
  has_many :events, through: :participations
  has_many :person_identifiers, dependent: :destroy
  has_many :links, as: :linkable, dependent: :destroy
  has_many :person_accesses, dependent: :destroy
  accepts_nested_attributes_for :person_identifiers, allow_destroy: true, reject_if: :all_blank
  accepts_nested_attributes_for :links, allow_destroy: true, reject_if: :all_blank

  # Identifier used to represent this person in URLs, e.g. /admin/people/:guid
  def main_identifier
    person_identifiers.order(Arel.sql('"order" NULLS LAST'), :source, :guid).first
  end

  def to_param
    main_identifier&.guid || id.to_s
  end

  # Resolve a URL param that may be either an internal id or a person_identifier guid.
  def self.find_by_param!(param)
    return find(param) if param.to_s.match?(/\A\d+\z/)

    joins(:person_identifiers).find_by!(person_identifiers: { guid: param })
  end

  # Somebody takes care of the profile, imports must not overwrite it anymore
  def managed?
    person_accesses.any?(&:granted?)
  end

  # Other people with the same name, who may or may not be the same person
  def namesakes
    Person.where(name: name).where.not(id: id)
  end

  # Merge this person into target: moves identifiers, links and participations, then destroys self.
  # Skips participant records that would duplicate an existing (target, event) pair.
  def merge_into!(target)
    raise ArgumentError, 'Cannot merge a person into itself' if target == self

    transaction do
      person_identifiers.update_all(person_id: target.id)
      participations.each do |p|
        p.update!(person_id: target.id) unless target.participations.exists?(event_id: p.event_id)
      end
      person_accesses.each do |access|
        existing = target.person_accesses.find_by(user_id: access.user_id)
        next access.update!(person: target) unless existing

        existing.grant!(access.granted_via) if access.granted? && !existing.granted?
      end
      links.each do |link|
        link.update!(linkable: target) unless target.links.exists?(url: link.url)
      end
      # destroy! would take everything along which is still cached here
      reload
      destroy!
    end
  end

  def self.ransackable_attributes(_auth_object = nil)
    %w[avatar_url created_at description email id name public_name updated_at uuid]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[events links participations person_accesses person_identifiers]
  end

  # Find or create a person by name
  def self.find_or_create_by_name(name)
    return nil if name.blank?

    find_by(name: name) || create(name: name)
  end

  # Convert a list of names to Person objects
  def self.from_names(names)
    Array(names).map { |name| find_or_create_by_name(name) }
  end

  def generate_uuid
    self.uuid ||= SecureRandom.uuid
  end
end
