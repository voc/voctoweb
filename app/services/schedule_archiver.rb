# frozen_string_literal: true

# Saves a schedule2 schedule, and the attachments and images it links to, before
# the system they come from is switched off.
class ScheduleArchiver
  include Downloader

  THREADS = 4

  Result = Struct.new(:saved, :present, :failed, keyword_init: true)

  def initialize(conference, directory)
    @conference = conference
    @directory = Pathname(directory)
  end

  def run
    @directory.mkpath
    @directory.join('schedule.v2.json').write(@conference.schedule_xml)

    result = Result.new(saved: 0, present: 0, failed: {})
    queue = Queue.new(files)
    lock = Mutex.new
    Array.new(THREADS) { Thread.new { work(queue, result, lock) } }.each(&:join)
    # which file belongs to which event
    @directory.join('files.json').write(JSON.pretty_generate(files.to_h { |url, path| [url, path] }))
    result
  end

  # @return [Array] of [url, path below the directory]
  def files
    @files ||= begin
      schedule = JSON.parse(@conference.schedule_xml).fetch('schedule')
      raise ArgumentError, 'only schedule2 is supported' unless schedule['events']

      events = schedule['events'].flat_map do |event|
        urls = (event['attachments'] || []).pluck('url') << event.dig('image', 'url')
        urls.map { |url| [url, 'events', event['guid']] }
      end
      persons = (schedule['persons'] || []).map { |person| [person.dig('avatar', 'url'), 'persons', person['guid']] }

      (events + persons).select { |url, *| url.to_s.start_with?('https://', 'http://') }.uniq(&:first)
                        .map { |url, kind, guid| [url, File.join(kind, safe(guid), safe(File.basename(URI.parse(url).path)))] }
    end
  end

  private

  # The schedule must not decide where we write to
  def safe(name)
    name.to_s.gsub(/[^\w.-]/, '_').sub(/\A\.+/, '_').presence || '_'
  end

  def work(queue, result, lock)
    while (url, path = queue.pop(true))
      target = @directory.join(path)
      next lock.synchronize { result.present += 1 } if target.size?

      error = fetch(url, target)
      lock.synchronize { error ? result.failed[url] = error : result.saved += 1 }
    end
  rescue ThreadError
    nil # queue is empty
  end

  # Downloads to a temporary name, so an interrupted run does not leave broken files
  def fetch(url, target)
    target.dirname.mkpath
    part = "#{target}.part"
    return 'download failed' unless download_to_file(url, part)

    File.rename(part, target)
    nil
  rescue StandardError => e
    FileUtils.rm_f(part)
    e.message
  end
end
