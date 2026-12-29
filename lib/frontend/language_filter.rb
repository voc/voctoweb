# frozen_string_literal: true

module Frontend
  # Narrows a list of events down to those available in a language: as the
  # original, as an interpretation (additional audio track) or as subtitles.
  class LanguageFilter
    TRACKS = %w[original interpretation subtitles].freeze

    # Unknown languages and tracks are ignored
    def initialize(events, language: nil, track: nil)
      @all_events = events
      @language = language if Languages.all.include?(language)
      @track = track if @language && TRACKS.include?(track)
    end
    attr_reader :language, :track

    def events
      return @all_events unless language

      ids = event_ids(language, track)
      @all_events.select { |event| ids.include?(event.id) }
    end

    # Languages to choose from, most frequent first
    def languages
      (index.keys | [language].compact).sort_by { |code| [-count(code), code] }
    end

    def count(language, track = nil)
      event_ids(language, track).size
    end

    private

    def event_ids(language, track)
      tracks = index.fetch(language, {})
      track ? tracks.fetch(track, Set.new) : tracks.values.reduce(Set.new, :|)
    end

    # language => track => ids of the events
    def index
      @index ||= {}.tap do |index|
        originals = @all_events.to_h { |event| [event.id, event.original_language.to_s.split('-')] }
        originals.each { |id, codes| add(index, codes, 'original', id) }

        recordings.where(mime_type: MimeType::VIDEO + MimeType::AUDIO).distinct.pluck(:event_id, :language).each do |id, codes|
          add(index, codes.to_s.split('-') - originals[id], 'interpretation', id)
        end

        # there is nothing to read yet in state "todo", "orig" is not a language
        recordings.subtitle.where.not(state: 'todo').where.not(language: 'orig').distinct.pluck(:event_id, :language).each do |id, code|
          add(index, [code], 'subtitles', id)
        end
      end
    end

    def recordings
      Recording.where(event_id: @all_events.map(&:id))
    end

    def add(index, languages, track, event_id)
      languages.each do |language|
        ((index[language] ||= {})[track] ||= Set.new) << event_id
      end
    end
  end
end
