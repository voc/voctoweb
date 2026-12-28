# frozen_string_literal: true

# Something a user has proven to own
class UserIdentity < ApplicationRecord
  belongs_to :user

  enum :provider, { fediverse: 'fediverse', email: 'email' }, validate: true

  normalizes :uid, with: ->(uid) { uid.strip.downcase }

  validates :uid, presence: true, uniqueness: { scope: :provider }
end
