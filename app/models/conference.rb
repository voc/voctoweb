class Conference < ApplicationRecord
  include Recent
  include Storage
  include AASM
  include ConferenceFeedHelpers
  include ConferencePresentation

  ASPECT_RATIO = ['4:3', '16:9']

  TYPES = {
    'Channel'          => 'Publisher or distribution grouping',
    'Movie'            => 'Feature-length standalone event/publication',
    'Grouping'         => 'Generic grouping',
    'VideoSeries'      => 'Video-specific grouping',
    'EventSeries'      => 'Generic recurring event',
    'ConferenceSeries' => 'Recurring conference',
    'Conference'       => 'Conference edition',
    'Festival'         => 'Festival edition',
    'Event'            => 'Generic event',
  }.freeze

  has_many :events, -> { order(release_date: :desc, id: :desc) }, dependent: :destroy
  has_many :recordings, through: :events
  has_and_belongs_to_many :organizers, class_name: 'Organisation', join_table: 'conferences_organizers'
  belongs_to :parent, class_name: 'Conference', optional: true
  has_many :children, class_name: 'Conference', foreign_key: :parent_id, dependent: :nullify, inverse_of: :parent

  normalizes :languages, with: ->(languages) { languages.compact_blank }

  scope :with_events, -> {
    where('event_last_released_at IS NOT NULL')
  }
  scope :with_recent_events, ->(n) {
    where('event_last_released_at IS NOT NULL')
      .order('event_last_released_at DESC')
      .limit(n)
  }
  scope :with_events_newer, ->(date) {
    where('event_last_released_at IS NOT NULL')
      .order('event_last_released_at DESC')
      .where('event_last_released_at > ?', date)
  }
  scope :with_events_older, ->(date) {
    where('event_last_released_at IS NOT NULL')
      .order('event_last_released_at DESC')
      .where('event_last_released_at < ?', date)
  }
  scope :currently_streaming, -> {
    where('(streaming ->> :key)::boolean', key: 'isCurrentlyStreaming')
  }

  # Conferences that have at least one recorded event (i.e. with a recording).
  # Note: distinct from .with_events above, which filters on released events
  # (event_last_released_at) which may not have any associated recordings.
  scope :with_recorded_events, -> { where('downloaded_events_count > 0') }

  validates :acronym, :slug, presence: true
  validates :acronym, :slug, uniqueness: true
  validates :slug, format: { with: %r{\A\w[\w-]*(?:/[\w-]+)*\z} }
  validate :schedule_url_valid
  validate :speakers_json_url_valid
  validate :slug_reachable
  validates :conference_type, inclusion: { in: TYPES.keys }, allow_blank: true
  validate :languages_known
  validate :parent_valid
  validate :organizer_slugs_known

  has_attached_directory :images,
    via: :images_path,
    url: Settings.static_url,
    url_path: Settings.folders[:images_webroot]

  has_attached_directory :recordings,
    via: :recordings_path,
    url: Settings.cdn_url,
    url_path: Settings.folders[:recordings_webroot]

  after_initialize :set_defaults, unless: :persisted?
  before_save { trim_paths }

  aasm column: :schedule_state do
    state :not_present, initial: true
    state :new
    state :downloading
    state :downloaded

    event :url_changed, after: :start_download! do
      transitions to: :new
    end

    event :start_download, after: :download! do
      transitions from: :new, to: :downloading
    end

    event :finish_download do
      transitions from: :downloading, to: :downloaded
    end
  end

  # keep this in sync with filters in app/admin/conference.rb
  def self.ransackable_attributes(*)
    %w[acronym title conference_type starts_at ends_at slug recordings_path images_path updated_at parent_id]
  end

  def set_defaults
    self.aspect_ratio ||= '16:9'
  end

  # True while a ScheduleApplyWorker job for this conference is queued, retrying, or
  # currently being processed — checked live in Sidekiq instead of a DB flag, so it
  # can never get stuck out of sync with reality.
  def schedule_importing?
    require 'sidekiq/api'

    matches = ->(klass, args) { klass == 'ScheduleApplyWorker' && args.first.to_i == id }

    Sidekiq::Queue.new.any? { |job| matches.call(job.klass, job.args) } ||
      Sidekiq::RetrySet.new.any? { |job| matches.call(job.klass, job.args) } ||
      Sidekiq::Workers.new.any? { |_pid, _tid, work| matches.call(work.job.klass, work.job.args) }
  end

  def schedule_parser
    content = schedule_xml.to_s
    if content.lstrip.start_with?('<')
      FahrplanParser::FahrplanParser.new(content)
    elsif JSON.parse(content).dig('schedule', 'events')
      Schedule2JsonParser::Schedule2JsonParser.new(content)
    else
      Schedule1JsonParser::Schedule1JsonParser.new(content, speakers_json: speakers_json.presence)
    end
  end

  def download!
    return unless schedule_url

    ScheduleDownloadWorker.perform_async(id)
  end

  # frontend generates logos like this:
  def logo_url
    if logo_exists?
      File.join Settings.static_url, images_path, logo
    else
      File.join Settings.static_url, 'unknown.png'
    end.freeze
  end

  def logo_img
    { type: 'logo', url: logo_url, mime_type: Marcel::MimeType.for(name: logo) } if logo_exists?
  end

  # list of all images assigned to this conference, includes banner, logos in light & dark variants, etc.
  def images
    images = []
    # fist add the logo if it exists, then add all other images
    images << logo_img if logo_exists?
    # add other images from metadata, if any
    images += (metadata || {}).fetch('images', []).map do |image|
      rest = image.except('filename').transform_keys(&:to_sym)
      mime_type = image['mime_type'].presence || Marcel::MimeType.for(name: image['filename'])
      { url: File.join(Settings.static_url, images_path, image['filename']), mime_type: mime_type, **rest }
    end
    images
  end

  def display_name
    acronym || id
  end

  store_accessor :metadata, %i[subtitles logo_does_not_contain_title]

  def subtitles?
    @conference&.metadata&.fetch('subtitles', false)
  end

  def subtitles=(val)
    if val == '1'
      self[:metadata]['subtitles'] = true
    else
      self[:metadata].delete('subtitles')
    end
  end

  def logo_does_not_contain_title=(val)
    if val == '1'
      self[:metadata]['logo_does_not_contain_title'] = true
    else
      self[:metadata].delete('logo_does_not_contain_title')
    end
  end

  def update_last_released_at_column
    last_date = events.maximum(:release_date)
    update_column(:event_last_released_at, last_date)
  end

  def update_downloaded_count!
    update_column :downloaded_events_count, Event.recorded_at(self).to_a.size
  end

  def recordings_url
    File.join(Settings.cdn_url, recordings_path).freeze
  end

  def aspect_ratio_width(high = true)
    case aspect_ratio
    when /16:9/
      high ? '640' : '188'
    when /4:3/
      high ? '400' : '120'
    end
  end

  def aspect_ratio_height(high = true)
    case aspect_ratio
    when /16:9/
      high ? '360' : '144'
    when /4:3/
      high ? '300' : '90'
    end
  end

  def parent_acronym
    parent&.acronym
  end

  def parent_acronym=(acronym)
    @parent_acronym = acronym
    self.parent = acronym.presence && Conference.find_by(acronym: acronym)
  end

  def organizer_slugs
    organizers.map(&:slug)
  end

  def organizer_slugs=(slugs)
    @organizer_slugs = Array(slugs).compact_blank
    self.organizers = Organisation.where(slug: @organizer_slugs)
  end

  private

  def languages_known
    return if Settings.languages.blank?

    unknown = Array(languages) - Settings.languages
    errors.add(:languages, "contains unknown languages: #{unknown.join(', ')}") if unknown.any?
  end

  def parent_valid
    errors.add(:parent_acronym, "no conference with acronym #{@parent_acronym}") if @parent_acronym.present? && parent.nil?

    visited = Set[self]
    ancestor = parent
    while ancestor
      unless visited.add?(ancestor)
        errors.add(:parent, 'cannot create or belong to a cycle')
        break
      end
      ancestor = ancestor.parent
    end
  end

  def organizer_slugs_known
    return if @organizer_slugs.nil?

    unknown = @organizer_slugs - organizers.map(&:slug)
    errors.add(:organizer_slugs, "contains unknown organisations: #{unknown.join(', ')}") if unknown.any?
  end

  def logo_exists?
    return if logo.blank?

    true
  end

  def slug_reachable
    return unless Conference.pluck(:slug).any? { |s| s.starts_with?(slug + '/') }

    errors.add :slug, "can't add conference below another conference"
  end

  def schedule_url_valid
    return unless schedule_url

    URI.parse(schedule_url)
  rescue URI::Exception
    errors.add :schedule_url, 'not a valid url'
  end

  def speakers_json_url_valid
    return unless speakers_json_url

    URI.parse(speakers_json_url)
  rescue URI::Exception
    errors.add :speakers_json_url, 'not a valid url'
  end

  def trim_paths
    logo.strip! unless logo.blank?
    schedule_url.strip! unless schedule_url.blank?
    speakers_json_url.strip! unless speakers_json_url.blank?
    images_path.strip! unless images_path.blank?
    recordings_path.strip! unless recordings_path.blank?
  end
end
