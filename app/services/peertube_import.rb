# Links videos on PeerTube instances to the talks of a conference. The videos
# are embedded, see ExternalVideo, and never copied.
#
# preview suggests a talk for each video, apply stores what a human decided on.
class PeertubeImport
  class Error < StandardError; end

  NEW_EVENT = 'new'.freeze

  Row = Struct.new(:video, :match, :imported, :allowed, keyword_init: true)
  Result = Struct.new(:imported, :errors, keyword_init: true)

  attr_reader :conference, :sources

  def initialize(conference, sources_text)
    @conference = conference
    @sources = Source.parse(sources_text)
  end

  def entries
    @entries ||= ScheduleEntry.for_conference(conference)
  end

  def preview
    matcher = Matcher.new(entries)
    imported = ExternalVideo.where(remote_id: videos.map(&:uuid)).includes(:event).index_by(&:remote_id)

    videos.map do |video|
      Row.new(video: video, match: matcher.match(video), imported: imported[video.uuid], allowed: allowed_hosts.include?(video.host))
    end
  end

  # @param mapping [Hash] video key => guid of the talk, or NEW_EVENT. Anything not listed is skipped.
  def apply(mapping)
    result = Result.new(imported: 0, errors: [])
    entries_by_guid = entries.index_by(&:guid)

    videos.each do |video|
      choice = mapping[video.key].presence or next
      entry = choice == NEW_EVENT ? video.to_schedule_entry : entries_by_guid[choice]
      next result.errors << "#{video.title}: talk #{choice} not found" unless entry
      next result.errors << "#{video.title}: #{video.host} is not enabled" unless allowed_hosts.include?(video.host)

      import(video, entry)
      result.imported += 1
    rescue ActiveRecord::RecordInvalid => e
      result.errors << "#{video.title}: #{e.message}"
    end
    result
  end

  private

  # The same video can be in several playlists
  def videos
    @videos ||= sources.flat_map(&:videos).uniq(&:key)
  end

  def allowed_hosts
    @allowed_hosts ||= ExternalVideoHost.enabled.pluck(:host).to_set
  end

  def import(video, entry)
    external_video = ActiveRecord::Base.transaction do
      event = entry.find_or_build_event(conference, language: video.language)
      event.release_date ||= video.published_at
      event.save!

      # a video which was assigned to another talk before moves to the new one
      record = ExternalVideo.find_or_initialize_by(provider: 'peertube', remote_id: video.uuid)
      previous_event = record.event
      record.update!(
        event: event, url: video.url, embed_url: nil, duration: video.duration, language: video.language,
        license: video.license, position: sources.index(video.source)
      )
      previous_event.touch if previous_event && previous_event != event
      record
    end
    ExternalVideoPreviewWorker.perform_async(external_video.id, video.preview_url) if video.preview_url
  end
end
