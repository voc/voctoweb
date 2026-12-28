# frozen_string_literal: true

# Single use token for the login link sent by mail. Only its digest is stored.
class LoginToken < ApplicationRecord
  LIFETIME = 30.minutes
  MAX_PER_HOUR = 5

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :email, format: { with: /\A[^@\s,;<>"]+@[^@\s,;<>"]+\.[^@\s,;<>"]+\z/ }, length: { maximum: 254 }

  scope :valid, -> { where(expires_at: Time.current..) }

  # @return [String, nil] the token, nil if the address got too many mails already
  def self.issue(email)
    where(created_at: ...1.day.ago).delete_all
    record = new(email: email)
    record.validate!
    return if where(email: record.email, created_at: 1.hour.ago..).count >= MAX_PER_HOUR

    token = SecureRandom.urlsafe_base64(32)
    record.update!(digest: digest(token), expires_at: LIFETIME.from_now)
    token
  end

  def self.lookup(token)
    valid.find_by(digest: digest(token))
  end

  # @return [String, nil] the address, only for the first caller
  def self.redeem(token)
    transaction do
      record = valid.lock.find_by(digest: digest(token))
      record&.update!(expires_at: Time.current - 1.second)
      record&.email
    end
  end

  def self.digest(token)
    Digest::SHA256.hexdigest(token.to_s)
  end
end
