# Hosts we are willing to embed videos from. Anything else is only linked.
class ExternalVideoHost < ApplicationRecord
  normalizes :host, with: ->(host) { host.strip.downcase }

  validates :host, presence: true, uniqueness: true, format: { with: /\A[a-z0-9]([a-z0-9.-]*[a-z0-9])?\z/ }
  validates :privacy_url, format: { with: %r{\Ahttps://\S+\z} }, allow_blank: true

  # The host list and its texts are part of cached event pages
  after_commit { Event.where(id: ExternalVideo.on_host(host).select(:event_id)).update_all(updated_at: Time.current) }

  scope :enabled, -> { where(enabled: true) }

  def self.enabled?(host)
    enabled.exists?(host: host)
  end

  # keep this in sync with filters in app/admin
  def self.ransackable_attributes(*)
    %w[host enabled]
  end
end
