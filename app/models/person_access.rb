# frozen_string_literal: true

# Allows a user to manage a person. Several users can manage the same person,
# e.g. a band, and a user can manage several people.
class PersonAccess < ApplicationRecord
  belongs_to :user
  belongs_to :person

  enum :state, { pending: 'pending', granted: 'granted', rejected: 'rejected' }, validate: true

  validates :person_id, uniqueness: { scope: :user_id }
  validates :message, length: { maximum: 1000 }

  # keep this in sync with filters in app/admin
  def self.ransackable_attributes(*)
    %w[state granted_via created_at]
  end

  def self.ransackable_associations(*)
    %w[user person]
  end

  def grant!(via)
    update!(state: 'granted', granted_via: via)
  end
end
