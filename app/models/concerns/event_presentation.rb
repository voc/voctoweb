# frozen_string_literal: true

# Presentation and URL generation methods for events
# Used by feeds, frontend, and other presentation layers
module EventPresentation
  extend ActiveSupport::Concern

  def title
    self[:title]&.strip
  end

  def tags
    self[:tags].compact.collect(&:to_s).collect(&:strip).map!(&:freeze)
  end

  def short_title
    return unless title

    title.truncate(40, omission: '…')
  end

  def short_description
    return unless description

    description.truncate(140)
  end

  # Display date for event (prefers event date, falls back to release date)
  def display_date
    d = date || release_date
    d.strftime('%Y-%m-%d') if d
  end

  def released_on_event_day?
    date && release_date && (date.to_date == release_date.to_date)
  end

  def poster_url
    if poster_filename.present?
      File.join(Settings.static_url, conference.images_path, poster_filename).freeze
    elsif relive_present?
      relive['thumbnail'].freeze
    else
      external_preview_url
    end
  end

  # URL to event thumbnail image
  # Falls back to relive thumbnail or conference logo if no thumb exists
  def thumb_url
    if thumb_filename_exists?
      File.join(Settings.static_url, conference.images_path, thumb_filename).freeze
    elsif relive_present?
      relive['thumbnail'].freeze
    else
      external_preview_url || conference.logo_url.freeze
    end
  end

  def timeline_url
    File.join(Settings.static_url, conference.images_path, timeline_filename).freeze if timelens_present?
  end

  def thumbnails_url
    File.join(Settings.static_url, conference.images_path, thumbnails_filename).freeze if thumb_filename_exists?
  end

  def timelens_present?
    timeline_filename.present? && thumbnails_filename.present?
  end

  def has_translation
    recordings.select { |x| x.languages.length > 1 }.present?
  end

  def filetypes(mime_types)
    recordings.by_mime_type(mime_types)
              .map { |x| [MimeType.humanized(x.mime_type), MimeType.display(x.mime_type)] }
              .uniq.to_h.sort
  end

  # Returns one video, used for the hd and sd download buttons.
  # Prefers files with multiple audio tracks (html5=0).
  def video_for_download(filetype, high_quality: true)
    recordings.video_without_slides
              .select { |x| MimeType.humanized(x.mime_type) == filetype && x.high_quality == high_quality }
              .min_by { |x| x.html5 ? 1 : 0 }
  end

  # Returns list of videos, one per quality/resolution.
  # Prefers files with multiple audio tracks (html5=0).
  def videos_for_download(filetype)
    recordings.video_without_slides
              .select   { |x| MimeType.humanized(x.mime_type) == filetype }
              .group_by { |x| x.height }
              .sort
              .reverse
              .map { |_height, group|
                group.min_by { |x| x.html5 ? 1 : 0 }
              }
  end

  def audio_recordings
    recordings.where(mime_type: MimeType::AUDIO)
              .sort_by { |x| x.language == original_language ? '' : x.language }
  end

  def audio_recordings_for_download(filetype)
    recordings.audio
              .select  { |x| MimeType.humanized(x.mime_type) == filetype }
              .sort_by { |x| x.language == original_language ? '' : x.language }
              .map     { |x| [x.language, x] }
              .to_h
  end

  def slides_for_download(filetype)
    recordings.slides
              .select  { |x| MimeType.humanized(x.mime_type) == filetype }
              .sort_by { |x| x.language == original_language ? '' : x.language }
              .map     { |x| [x.language, x] }
              .to_h
  end

  def slide
    slides = recordings.slides
    return if slides.empty?

    seen = Hash[slides.map { |r| [r.mime_type, r] }]
    MimeType::SLIDES.each { |mt| return seen[mt] if seen.key?(mt) }
    seen.first[1]
  end

  def clappr_sources
    mpd = recordings.by_mime_type('application/dash+xml').first
    other = videos_sorted_by_language.map { |recording| recording.url }
    mpd.nil? ? other : [mpd] + other
  end

  def clappr_subtitles
    recordings.subtitle.map do |track|
      {
        lang: track.language_iso_639_1,
        label: track.language_label,
        src: track.cors_url,
      }
    end
  end

  def related_event_ids(n)
    return conference.events.ids unless metadata.key?('related')

    metadata['related'].keys.shuffle[0..n - 1]
  end

  def next_from_conference(n)
    events = conference.events.to_a
    pos = events.index(self) + 1
    pos = 0 if pos >= events.count
    events[pos..pos + n - 1]
  end

  def playlist
    related_ids = related_event_ids(20)
    [self] + Event.where(id: related_ids).includes(:conference).to_a
  end

  # Videos on other hosts, best copy first. Our own recordings always win.
  def playable_external_videos
    return [] if recordings.video.present?

    external_videos.select(&:available?)
  end

  # Our copy of the preview image of an external video
  def external_preview_url
    path = playable_external_videos.filter_map(&:preview_url).first
    "#{Settings.frontend_url}#{path}".freeze if path
  end

  # Only the preliminary stream recording is there, neither a final release nor an external video
  def only_relive_present?
    relive_present? && recordings.video.blank? && playable_external_videos.empty?
  end

  # Check if event has relive metadata
  def relive_present?
    return unless conference.metadata['relive'].present?

    conference.metadata['relive'].any? { |r| r['guid'] == guid }
  end

  # Get relive metadata for this event
  def relive
    conference.metadata['relive']&.find { |r| r['guid'] == guid }
  end

  private

  # Helper to check if thumb filename exists
  def thumb_filename_exists?
    return if thumb_filename.blank?

    true
  end
end
