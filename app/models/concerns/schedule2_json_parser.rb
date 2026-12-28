# frozen_string_literal: true

# Parser for the c3voc hub schedule2 format (https://c3voc.de/schema/schedule2).
# Events are a flat array at schedule.events[].
# Full person records live at schedule.persons[] and are referenced by guid
# from each event's participants[].
module Schedule2JsonParser
  class Schedule2JsonParser
    ROLE_MAP = {
      'SPEAKER'     => :speaker,
      'MODERATOR'   => :moderator,
      'CONTRIBUTOR' => :contributor,
      'HOST'        => :moderator,
      'GUEST'       => :contributor
    }.freeze

    # Only useful during the event, or without a counterpart in Link
    IGNORED_LINK_TYPES = %w[FEEDBACK INTERPRETATION].freeze
    SLIDES_TITLE = /slides|folien|pr(ä|ae)sentation|presentation/i

    def initialize(json)
      data = JSON.parse(json)['schedule']
      @base_url = data['baseUrl'].presence || data.dig('conference', 'url')
      @events  = data['events'] || []
      @persons = data['persons']&.index_by { |p| p['guid'] } || {}
    end

    def event_info_by_guid
      @event_info_by_guid ||= @events.each_with_object({}) do |ev, hash|
        next unless ev['guid']

        info = {
          id:          nil,
          title:       ev['title'],
          description: ev['abstract'].presence || localized(ev['description'], ev['languages']),
          tags:        [ev.dig('track', 'slug')].compact,
          date:        ev['start'],
          subtitle:    ev['subtitle'],
          slug:        ev['slug'],
          link:        ev['url'],
          persons:     (ev['participants'] || []).map { |p| person_name(p) }
        }
        language = original_language(ev['languages'])
        info[:original_language] = language if language
        hash[ev['guid']] = info
      end
    end

    # Links and attachments of the events, as attributes for Link
    def links_by_event_guid
      @links_by_event_guid ||= @events.each_with_object({}) do |ev, hash|
        next unless ev['guid']

        attachments = (ev['attachments'] || []).map { |file| parse_attachment(file) }
        hash[ev['guid']] = (attachments + parse_links(ev['links'], Link::EVENT_LINK_TYPES)).compact.uniq { |link| link[:url] }
      end
    end

    def do_not_record_guids
      @do_not_record_guids ||= @events.select { |ev| Array(ev['flags']).include?('DO_NOT_RECORD') }.map { |ev| ev['guid'] }
    end

    def persons_by_event_guid
      @persons_by_event_guid ||= @events.each_with_object({}) do |ev, hash|
        next unless ev['guid']

        hash[ev['guid']] = (ev['participants'] || []).map { |p| parse_participant(p) }
      end
    end

    private

    def person_name(participant)
      @persons.dig(participant['guid'], 'name') || participant['name']
    end

    def parse_participant(participant)
      full = @persons[participant['guid']] || {}
      {
        guid:        participant['guid'],
        name:        full['name'] || participant['name'],
        public_name: nil,
        avatar_url:  full.dig('avatar', 'url'),
        description: full['biography'],
        url:         full['url'],
        role:        ROLE_MAP.fetch(participant['role'], :speaker),
        links:       parse_links(full['links'], Link::PERSON_LINK_TYPES)
      }
    end

    # Texts are either a string, or an object with one text per language
    def localized(text, languages)
      return text unless text.is_a?(Hash)

      (Array(languages) + %w[en de]).filter_map { |language| text[language].presence }.first || text.values.find(&:present?)
    end

    # With several languages the schedule does not tell which one is the original
    def original_language(languages)
      Languages.from_iso_639_1(languages.first) if languages&.one?
    end

    def parse_links(links, allowed_types)
      (links || []).filter_map do |link|
        next if IGNORED_LINK_TYPES.include?(link['type'])

        url = absolute_url(link['url'])
        type = allowed_types.include?(link['type']) ? link['type'] : 'RELATED'
        { url: url, name: link['title'].presence || url, link_type: type } if url
      end
    end

    def parse_attachment(file)
      url = absolute_url(file['url'])
      title = file['title'].to_s
      { url: url, name: title.presence || File.basename(url), link_type: title.match?(SLIDES_TITLE) ? 'SLIDES' : 'RELATED' } if url
    end

    def absolute_url(url)
      absolute = url.to_s.start_with?('/') && @base_url ? URI.join(@base_url, url).to_s : url.to_s
      absolute if absolute.match?(%r{\Ahttps?://\S+\z})
    rescue URI::InvalidURIError
      nil
    end
  end
end
