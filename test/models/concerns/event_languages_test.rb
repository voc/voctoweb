require 'test_helper'

class EventLanguagesTest < ActiveSupport::TestCase
  setup do
    @event = create(:event, original_language: 'deu')
  end

  def add(**attributes)
    create(:recording, event: @event, filename: "#{SecureRandom.hex(4)}.webm", **attributes)
  end

  def add_subtitle(**attributes)
    add(mime_type: 'text/vtt', html5: false, folder: SecureRandom.hex(4), **attributes)
  end

  test 'collects and splits languages of audio and video recordings' do
    add(language: 'deu-eng', html5: false)
    add(language: 'fra', mime_type: 'audio/mpeg')
    assert_equal %w[deu eng fra], @event.reload.audio_languages
  end

  test 'ignores slides' do
    add(language: 'deu')
    add(language: 'eng', folder: 'slides-h264-hd')
    assert_equal %w[deu], @event.reload.audio_languages
  end

  test 'ignores placeholder subtitles and the orig language' do
    add_subtitle(language: 'eng', state: 'todo')
    add_subtitle(language: 'orig', state: 'complete')
    assert_empty @event.reload.subtitle_languages

    add_subtitle(language: 'fra', state: 'auto')
    assert_equal %w[fra], @event.reload.subtitle_languages
    assert_empty @event.audio_languages
  end

  test 'follows updates, removal and moves of recordings' do
    recording = add(language: 'eng')
    recording.update!(language: 'fra')
    assert_equal %w[fra], @event.reload.audio_languages

    other = create(:event)
    recording.update!(event: other)
    assert_empty @event.reload.audio_languages
    assert_equal %w[fra], other.reload.audio_languages

    recording.destroy
    assert_empty other.reload.audio_languages
  end

  test 'event with recordings can be destroyed' do
    add(language: 'eng')
    @event.reload.destroy
    refute Event.exists?(@event.id)
  end

  test 'language scopes' do
    add(language: 'deu-eng', html5: false)
    add_subtitle(language: 'fra', state: 'complete')
    native = create(:event, original_language: 'eng')
    mixed = create(:event, original_language: 'eng-deu')
    create(:recording, event: mixed, language: 'eng-deu', html5: false)

    assert_equal [native, mixed].sort_by(&:id), Event.originally_in('eng').sort_by(&:id)
    assert_equal [@event, native, mixed].sort_by(&:id), Event.spoken_in('eng').sort_by(&:id)
    assert_equal [@event], Event.translated_into('eng').to_a
    assert_empty Event.spoken_in('fra')
    assert_equal [@event], Event.spoken_or_subtitled_in('fra').to_a
    assert_equal %w[deu eng fra], Event.available_languages.sort
  end
end
