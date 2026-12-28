# A talk from the conference's schedule, which does not have to exist as event yet
ScheduleEntry = Struct.new(:guid, :title, :subtitle, :slug, :description, :persons, :track, :room,
                           :day, :date, :duration, :language, :url, :links, keyword_init: true) do
  # All talks of the schedule.xml, plus events which are not part of it
  def self.for_conference(conference)
    entries = from_xml(conference.schedule_xml)
    known = entries.map(&:guid).to_set
    entries + conference.events.reject { |event| known.include?(event.guid) }.map { |event| from_event(event) }
  end

  def self.from_xml(xml)
    # some schedules have whitespace before the XML declaration
    Nokogiri::XML(xml.to_s.strip).xpath('/schedule/day').flat_map do |day|
      day.xpath('room/event').map { |node| from_node(node, day['date'], node.parent['name']) }
    end.select { |entry| entry.guid.present? && entry.title.present? }
  end

  def self.from_event(event)
    new(guid: event.guid, title: event.title, subtitle: event.subtitle, persons: event.persons,
        day: event.date&.to_date&.iso8601, links: [])
  end

  def self.from_node(node, day, room)
    text = ->(name) { node.at_xpath(name)&.text&.strip.presence }
    start = text['date']
    # old schedules only have a time, it belongs to the day it is listed on
    start = [day, text['start']].compact.join(' ') unless start.to_s.include?('T')

    new(
      guid: node['guid'], title: text['title'], subtitle: text['subtitle'], slug: text['slug'],
      description: plain_text(text['abstract'] || text['description']),
      persons: node.xpath('persons/person').map { |person| person.text.strip },
      track: text['track'], room: text['room'] || room, day: day, date: start,
      duration: parse_duration(text['duration']), language: Languages.from_iso_639_1(text['language']), url: text['url'],
      links: node.xpath('links/link').map { |link| { url: link['href'].to_s.strip, title: link.text.strip } }
    )
  end
  private_class_method :from_node

  # Some conferences publish HTML, event descriptions are Markdown
  def self.plain_text(text)
    return text unless text&.match?(%r{</?(p|br|ul|ol|li|a|div|h\d)\b}i)

    with_breaks = text.gsub(%r{<li\b[^>]*>}i, "\n- ").gsub(%r{<br\s*/?>}i, "\n").gsub(%r{</(p|ul|ol|div|h\d)>}i, "\n\n")
    Nokogiri::HTML5.fragment(with_breaks).text.gsub(/[ \t]+\n/, "\n").gsub(/\n{3,}/, "\n\n").strip
  end

  # HH:MM or HH:MM:SS, in seconds
  def self.parse_duration(text)
    return unless text.to_s.match?(/\A\d+:\d{2}(:\d{2})?\z/)

    hours, minutes, seconds = text.split(':').map(&:to_i)
    (hours * 3600) + (minutes * 60) + seconds.to_i
  end

  # The event of this talk, a new one if we do not have it yet
  def find_or_build_event(conference, language: nil)
    event = Event.find_by(guid: guid)
    if event && event.conference_id != conference.id
      raise ActiveRecord::RecordInvalid.new(event), "#{guid} belongs to #{event.conference.acronym}"
    end

    event || conference.events.build(
      guid: guid, title: title, subtitle: subtitle, slug: unique_slug(conference), description: description,
      persons: persons || [], tags: [track].compact, date: date, link: url,
      original_language: self.language || language || default_language(conference)
    )
  end

  private

  def default_language(conference)
    Languages.from_iso_639_1(conference.languages&.first) || 'eng'
  end

  # Slugs are part of the event URL, and unique over all conferences
  def unique_slug(conference)
    base = (slug || title.parameterize.presence || guid).tr('/', '-')
    [base, "#{conference.acronym}-#{base}"].find { |candidate| !Event.exists?(slug: candidate) } || "#{conference.acronym}-#{guid}"
  end
end
