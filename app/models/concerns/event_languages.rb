require 'active_support/concern'

# Languages an event is available in, derived from its recordings and stored in
# the array columns `audio_languages` and `subtitle_languages`.
module EventLanguages
  extend ActiveSupport::Concern

  # Subtitle state of a placeholder, which has no usable content yet
  UNUSABLE_SUBTITLE_STATE = 'todo'.freeze

  ORIGINAL_LANGUAGE_SQL = "ARRAY[?]::varchar[] <@ string_to_array(events.original_language, '-')::varchar[]".freeze
  AUDIO_LANGUAGE_SQL = 'events.audio_languages @> ARRAY[?]::varchar[]'.freeze
  SUBTITLE_LANGUAGE_SQL = 'events.subtitle_languages @> ARRAY[?]::varchar[]'.freeze

  included do
    scope :originally_in, ->(language) { where(ORIGINAL_LANGUAGE_SQL, language) }
    # The original language may be missing in audio_languages, if an event has
    # no recordings yet (e.g. relive).
    scope :spoken_in, ->(language) { originally_in(language).or(where(AUDIO_LANGUAGE_SQL, language)) }
    # IS NOT TRUE also keeps events without an original language
    scope :translated_into, ->(language) {
      where(AUDIO_LANGUAGE_SQL, language).where("(#{ORIGINAL_LANGUAGE_SQL}) IS NOT TRUE", language)
    }
    scope :spoken_or_subtitled_in, ->(language) { spoken_in(language).or(where(SUBTITLE_LANGUAGE_SQL, language)) }
  end

  class_methods do
    # All languages the events of the current scope are available in
    def available_languages
      rows = reorder(nil).pluck(:original_language, :audio_languages, :subtitle_languages)
      rows.flat_map { |original, audio, subtitles| original.to_s.split('-') + audio + subtitles }.uniq
    end
  end

  # Uses a fresh query by default, pass preloaded recordings to avoid it.
  # Skips callbacks, callers have to touch the event if needed.
  # Returns whether the languages differ from the ones loaded before.
  def update_languages!(current_recordings = Recording.where(event_id: id))
    subtitles, media = current_recordings.partition(&:subtitle?)
    audio = media.select { |r| (r.video? || r.audio?) && !r.folder.to_s.include?('slides') }
    usable_subtitles = subtitles.reject { |r| r.state == UNUSABLE_SUBTITLE_STATE }

    languages = {
      audio_languages: known_languages(audio),
      subtitle_languages: known_languages(usable_subtitles)
    }
    changed = languages.any? { |column, value| self[column] != value }
    # always write, this instance may be stale
    update_columns(languages)
    changed
  end

  private

  def known_languages(recordings)
    recordings.flat_map { |r| r.language.to_s.split('-') }.uniq.intersection(Languages.selectable).sort
  end
end
