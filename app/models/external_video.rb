# A video that is hosted elsewhere. It is embedded, never copied to our CDN, and
# the frontend must not contact its host before the visitor agreed to it.
class ExternalVideo < ApplicationRecord
  PROVIDERS = %w[peertube file].freeze

  # A single failed check might be a hiccup, hide the video on the second one
  MAX_FAILED_CHECKS = 2

  HTTPS_URL = %r{\Ahttps://[^/\s@:]+/\S*\z}

  belongs_to :event
  has_one :preview, class_name: 'ExternalVideoPreview', dependent: :delete

  scope :available, -> { where(failed_checks: ...MAX_FAILED_CHECKS) }
  scope :ranked, -> { order(:position, :id) }
  scope :on_host, ->(host) { where('url LIKE ?', "https://#{sanitize_sql_like(host)}/%") }

  validates :provider, inclusion: { in: PROVIDERS }
  validates :url, format: { with: HTTPS_URL }, uniqueness: { scope: :event_id }
  validates :embed_url, format: { with: HTTPS_URL }, if: :peertube?
  validates :language, inclusion: { in: Languages.all }, allow_blank: true
  validate :same_host
  validate :files_valid

  before_validation :set_peertube_embed_url, if: :peertube?
  after_save { event.touch }
  after_save { event.conference.update_downloaded_count! }
  after_save { update_event_duration if saved_change_to_duration? }
  after_destroy { event.touch }
  after_destroy { event.conference.update_downloaded_count! }

  # keep this in sync with filters in app/admin
  def self.ransackable_attributes(*)
    %w[provider url remote_id failed_checks event_id updated_at]
  end

  def self.ransackable_associations(*)
    %w[event]
  end

  def peertube?
    provider == 'peertube'
  end

  def available?
    failed_checks < MAX_FAILED_CHECKS
  end

  def host
    self.class.host_of(url)
  end

  def self.host_of(url)
    URI.parse(url.to_s).host&.downcase
  rescue URI::InvalidURIError
    nil
  end

  def host_settings
    @host_settings ||= ExternalVideoHost.enabled.find_by(host: host)
  end

  # Without an approved host visitors only get a link to the original
  def embeddable?
    host_settings.present?
  end

  # Files a browser can play, subtitles are listed separately because browsers
  # refuse to load them from hosts which do not send CORS headers
  def playable_files
    files.select { |file| file['mime_type'].to_s.start_with?('video/', 'audio/') }
  end

  def preview_url
    return if preview_digest.blank?

    Rails.application.routes.url_helpers.external_video_preview_path(id, v: preview_digest)
  end

  def store_preview(data, content_type)
    transaction do
      (preview || build_preview).update!(data: data, content_type: content_type)
      update!(preview_digest: Digest::SHA256.hexdigest(data).first(16))
    end
  end

  # ActiveAdmin workaround: edit files as JSON
  def files_raw
    JSON.pretty_generate(files)
  end

  def files_raw=(value)
    self.files = JSON.parse(value.presence || '[]')
  rescue JSON::ParserError
    self.files = 'invalid'
  end

  private

  # /videos/watch/<id>, /w/<id> and /videos/embed/<id> share the same id
  def set_peertube_embed_url
    return if embed_url.present?

    id = url.to_s[%r{\Ahttps://[^/]+/(?:w|videos/watch|videos/embed)/([\w-]+)}, 1]
    self.embed_url = "https://#{host}/videos/embed/#{id}" if id
  end

  # The consent names one host, so everything loaded afterwards has to be there
  def same_host
    urls = [embed_url.presence, *Array(files).map { |file| file['url'] if file.is_a?(Hash) }].compact
    errors.add(:url, 'has to be on the same host as the embed and the files') if urls.any? { |u| self.class.host_of(u) != host }
  end

  def files_valid
    valid = files.is_a?(Array) && files.all? { |file| file.is_a?(Hash) && file['url'].to_s.match?(HTTPS_URL) && file['mime_type'].present? }
    return errors.add(:files, 'must be a list of {url, mime_type, label}') unless valid

    errors.add(:files, 'must contain a playable file') if provider == 'file' && playable_files.empty?
  end

  def update_event_duration
    return if duration.blank? || event.recordings.exists?

    event.update_column(:duration, duration)
  end
end
