class PeertubeImport
  # Finds the talk a video belongs to by comparing title and speakers. Only clear
  # results are marked as safe, everything else is for a human to decide.
  class Matcher
    TITLE_WEIGHT = 0.6
    PERSON_WEIGHT = 0.4
    SAFE_TITLE = 0.6
    SAFE_MARGIN = 0.25

    Match = Struct.new(:entry, :score, :safe, keyword_init: true)

    def initialize(entries)
      @entries = entries
      @words = entries.to_h { |entry| [entry, words(entry.title)] }
      @persons = entries.to_h { |entry| [entry, entry.persons.to_a.map { |person| words(person, min_length: 1) }.reject(&:empty?)] }
    end

    def match(video)
      video_words = words(video.title)
      all_words = words(video.title, min_length: 1)
      candidates = candidates(video.source).map { |entry| rate(entry, video_words, all_words) }
                                           .sort_by { |rated| -rated[:score] }
      best, second = candidates.first(2)
      return Match.new(score: 0, safe: false) if best.nil? || best[:score].zero?

      margin = best[:score] - (second ? second[:score] : 0)
      Match.new(entry: best[:entry], score: best[:score], safe: best[:title] >= SAFE_TITLE && margin >= SAFE_MARGIN)
    end

    private

    # A hint without any matching talk is ignored, room names often differ from the schedule
    def candidates(source)
      result = @entries
      result = narrow(result) { |entry| entry.day == source.day } if source&.day
      result = narrow(result) { |entry| words(entry.room.to_s) == words(source.room) } if source&.room
      result
    end

    def narrow(entries, &block)
      entries.select(&block).presence || entries
    end

    def rate(entry, video_words, all_words)
      title_words = @words[entry]
      title = title_words.empty? ? 0 : (title_words & video_words).size.fdiv(title_words.size)
      person = @persons[entry].any? { |name| name.subset?(all_words) } ? 1 : 0
      { entry: entry, title: title, score: (title * TITLE_WEIGHT) + (person * PERSON_WEIGHT) }
    end

    def words(text, min_length: 3)
      ActiveSupport::Inflector.transliterate(text.to_s.unicode_normalize(:nfkc).delete("\u00AD"), locale: :en)
                              .downcase.scan(/[a-z0-9]+/).select { |word| word.length >= min_length }.to_set
    end
  end
end
