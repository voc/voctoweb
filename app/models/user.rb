# frozen_string_literal: true

# Somebody who logged in on the website, e.g. a speaker. Admins are AdminUsers.
# A user can have several identities to log in with, and manage several people.
class User < ApplicationRecord
  class IdentityTaken < StandardError; end

  has_many :identities, class_name: 'UserIdentity', dependent: :destroy
  has_many :person_accesses, dependent: :destroy
  has_many :people, -> { merge(PersonAccess.granted) }, through: :person_accesses, source: :person

  # @param current_user [User, nil] adds the identity to this user, instead of switching to another
  def self.login(provider:, uid:, name: nil, current_user: nil)
    transaction do
      identity = UserIdentity.find_by(provider: provider, uid: UserIdentity.normalize_value_for(:uid, uid))
      raise IdentityTaken if identity && current_user && identity.user != current_user

      user = identity&.user || current_user || create!(name: name.presence&.truncate(100))
      user.identities.create!(provider: provider, uid: uid) unless identity
      user.update!(last_login_at: Time.current)
      user
    end
  end

  # keep this in sync with filters in app/admin
  def self.ransackable_attributes(*)
    %w[name created_at last_login_at]
  end

  def self.ransackable_associations(*)
    %w[identities people person_accesses]
  end

  def display_name
    name.presence || identities.first&.uid || "User #{id}"
  end

  # People who most likely are this user, because a trusted source told us the
  # Fediverse account or email address the user has proven to own.
  def claimable_people
    emails = identities.email.pluck(:uid)
    accounts = identities.fediverse.pluck(:uid).to_set

    by_email = emails.any? ? Person.where('LOWER(email) IN (?)', emails).to_a : []
    (by_email + people_with_accounts(accounts)).uniq - people.to_a
  end

  private

  def people_with_accounts(accounts)
    return [] if accounts.empty?

    names = accounts.map { |account| "%#{Link.sanitize_sql_like(account.split('@').first)}%" }
    links = Link.where(linkable_type: 'Person', link_type: 'ACTIVITYPUB').where('url ILIKE ANY (ARRAY[?])', names).includes(:linkable)
    links.select { |link| accounts.include?(FediverseAccount.from_url(link.url)) }.filter_map(&:linkable)
  end
end
