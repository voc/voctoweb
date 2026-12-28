# Imports talks whose schedule entry links to video files on the conference's
# own server, like FOSDEM does. The files are embedded, see ExternalVideo, and
# never copied. No matching needed, the links are part of the talk.
class ScheduleVideoImport
  MIME_TYPES = {
    '.webm' => 'video/webm',
    '.mp4' => 'video/mp4',
    '.vtt' => 'text/vtt'
  }.freeze

  Result = Struct.new(:imported, :errors, keyword_init: true)

  attr_reader :conference

  def initialize(conference)
    @conference = conference
  end

  # @return [Hash] schedule entry => files, for talks with a video on an enabled host
  def talks
    @talks ||= entries.to_h { |entry| [entry, files(entry)] }.select { |_, files| files.any? { |file| video?(file) } }
  end

  # Hosts the schedule links videos on, but which nobody has enabled yet
  def missing_hosts
    hosts = entries.flat_map { |entry| video_links(entry).select { |file| video?(file) } }.map { |file| ExternalVideo.host_of(file[:url]) }
    hosts.compact.uniq - enabled_hosts
  end

  def run
    result = Result.new(imported: 0, errors: [])
    talks.each do |entry, files|
      import(entry, files)
      result.imported += 1
    rescue ActiveRecord::RecordInvalid => e
      result.errors << "#{entry.title}: #{e.message}"
    end
    result
  end

  private

  def entries
    @entries ||= ScheduleEntry.from_xml(conference.schedule_xml)
  end

  def enabled_hosts
    @enabled_hosts ||= ExternalVideoHost.enabled.pluck(:host)
  end

  def video?(file)
    file[:mime_type].start_with?('video/')
  end

  def video_links(entry)
    entry.links.filter_map do |link|
      next unless link[:url].match?(ExternalVideo::HTTPS_URL)

      mime_type = MIME_TYPES[File.extname(link[:url]).downcase]
      { url: link[:url], mime_type: mime_type, label: link[:title].presence } if mime_type
    end
  end

  # The visitor agrees to one host, so all files have to come from the same one
  def files(entry)
    by_host = video_links(entry).group_by { |file| ExternalVideo.host_of(file[:url]) }
    host = enabled_hosts.find { |enabled| by_host[enabled]&.any? { |file| video?(file) } }
    by_host.fetch(host, [])
  end

  def import(entry, files)
    ActiveRecord::Base.transaction do
      event = entry.find_or_build_event(conference)
      # Release at the date of the talk. Hundreds of old talks would push
      # everything else off the start page otherwise.
      event.release_date ||= entry.day
      # feeds only contain our own recordings
      event.skip_feed_updates = true
      event.save! if event.changed?

      video = event.external_videos.find_or_initialize_by(provider: 'file')
      video.assign_attributes(url: main_file(files)[:url], files: files.map(&:stringify_keys),
                              duration: entry.duration, language: entry.language)
      video.save! if video.changed?
    end
  end

  # MP4 plays nearly everywhere, that is what we link to
  def main_file(files)
    videos = files.select { |file| video?(file) }
    videos.find { |file| file[:mime_type] == 'video/mp4' } || videos.first
  end
end
