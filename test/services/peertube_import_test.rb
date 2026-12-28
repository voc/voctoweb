require 'test_helper'
require 'minitest/mock'

class PeertubeImportTest < ActiveSupport::TestCase
  PLAYLIST = 'https://tube.example/w/p/abc'.freeze

  setup do
    create(:external_video_host)
    @conference = create(:conference, schedule_xml: schedule)
  end

  def schedule
    talks = [
      ['guid-1', 'Die eigene Instanz betreiben', ['Alice Müller'], '2026-09-12', 'Main'],
      ['guid-2', 'Moderation im Fediverse', ['Bob'], '2026-09-12', 'Main'],
      ['guid-3', 'Moderation im Verein', ['Carol'], '2026-09-13', 'Side']
    ]
    events = talks.map do |guid, title, persons, day, room|
      <<~XML
        <day date="#{day}"><room name="#{room}"><event guid="#{guid}">
          <date>#{day}T10:00:00+02:00</date><start>10:00</start><duration>00:30</duration><room>#{room}</room>
          <slug>#{guid}-slug</slug><url>https://example.org/#{guid}</url><title>#{title}</title><subtitle/>
          <track>Fedi</track><language>de</language><abstract>&lt;p&gt;Text &amp;amp; mehr&lt;/p&gt;</abstract>
          <persons>#{persons.map { |name| "<person>#{name}</person>" }.join}</persons>
        </event></room></day>
      XML
    end
    "\n<?xml version=\"1.0\"?><schedule>#{events.join}</schedule>"
  end

  def video(uuid, name, **extra)
    { uuid: uuid, name: name, url: "https://tube.example/videos/watch/#{uuid}", duration: 1700,
      language: { id: 'de' }, licence: { label: 'CC BY 4.0' }, publishedAt: '2026-10-01T10:00:00.000Z',
      previewPath: '/lazy-static/previews/a.jpg' }.merge(extra).deep_stringify_keys
  end

  def with_videos(*videos)
    body = { 'total' => videos.size, 'data' => videos.map { |item| { 'video' => item } } }
    requested = []
    ExternalHttp.stub(:get_json, ->(url) { requested << url; body }) { yield requested }
  end

  def preview(text = PLAYLIST)
    PeertubeImport.new(@conference, text).preview
  end

  test 'only clear matches are safe' do
    with_videos(video('u1', 'Alice Mueller: Die eigene Instanz betreiben (Fediday 2026)'), video('u2', 'Moderation'), video('u3', 'Aftershow')) do
      clear, ambiguous, unknown = preview.map(&:match)
      assert_equal ['guid-1', true], [clear.entry.guid, clear.safe]
      refute ambiguous.safe
      refute unknown.safe
      assert_nil unknown.entry
    end
  end

  test 'day and room narrow down the talks, unknown rooms are ignored' do
    with_videos(video('u2', 'Moderation Carol')) do
      assert_equal 'guid-3', preview("#{PLAYLIST} | 2026-09-13 | side").first.match.entry.guid
      assert_equal 'guid-3', preview("#{PLAYLIST} | 2026-09-13 | Theatre Hall").first.match.entry.guid
      assert_equal 'guid-2', preview("#{PLAYLIST} | 2026-09-12").first.match.entry.guid
    end
  end

  test 'requests the api of playlists, channels and videos' do
    with_videos do |requested|
      ['https://tube.example/w/p/abc', 'https://tube.example/c/fediday/videos', 'https://tube.example/video-channels/a@b.example'].each { |url| preview(url) }
      assert_equal %w[video-playlists/abc/videos video-channels/fediday/videos video-channels/a@b.example/videos],
                   requested.map { |url| url[%r{/api/v1/(.*)\?}, 1] }
    end
  end

  test 'does not contact hosts which are not enabled' do
    ExternalHttp.stub(:get_json, ->(_) { flunk }) do
      assert_raises(PeertubeImport::Error) { preview('https://internal.example/w/p/abc') }
      assert_raises(PeertubeImport::Error) { preview('file:///etc/passwd') }
      assert_raises(PeertubeImport::Error) { preview('https://tube.example/about') }
    end
  end

  test 'creates the event from the schedule' do
    with_videos(video('u1', 'Instanz')) do
      result = PeertubeImport.new(@conference, PLAYLIST).apply('tube.example/u1' => 'guid-1')
      assert_equal [1, []], [result.imported, result.errors]
    end
    event = Event.find_by!(guid: 'guid-1')
    assert_equal ['Die eigene Instanz betreiben', 'guid-1-slug', 'deu', ['Alice Müller'], ['Fedi'], 1700, 'Text & mehr'],
                 [event.title, event.slug, event.original_language, event.persons, event.tags, event.duration, event.description]
    assert_equal '2026-10-01', event.release_date.to_date.iso8601
    assert_equal 'https://tube.example/videos/embed/u1', event.external_videos.sole.embed_url
    assert_equal 1, @conference.reload.downloaded_events_count
  end

  test 'keeps the data of existing events' do
    event = create(:event, conference: @conference, guid: 'guid-1', title: 'Edited', slug: 'edited')
    with_videos(video('u1', 'Instanz')) { PeertubeImport.new(@conference, PLAYLIST).apply('tube.example/u1' => 'guid-1') }
    assert_equal 'Edited', event.reload.title
    assert_equal 1, event.external_videos.count
  end

  test 'videos without schedule become events, importing twice changes nothing' do
    with_videos(video('u9', 'Keynote', language: { id: nil })) do
      2.times { PeertubeImport.new(@conference, PLAYLIST).apply('tube.example/u9' => PeertubeImport::NEW_EVENT) }
      assert_equal 1, @conference.events.count
      assert_equal 1, ExternalVideo.count
      assert_equal 'Keynote', preview.first.imported.event.title
    end
  end

  test 'a video can be moved to another talk' do
    with_videos(video('u1', 'Instanz')) do
      %w[guid-1 guid-2].each { |guid| PeertubeImport.new(@conference, PLAYLIST).apply('tube.example/u1' => guid) }
    end
    assert_equal 'guid-2', ExternalVideo.sole.event.guid
    assert_equal 1, @conference.reload.downloaded_events_count
  end

  test 'videos which are not selected or unknown are skipped' do
    foreign = create(:event, guid: 'guid-2')
    with_videos(video('u1', 'A'), video('u2', 'B'), video('u3', 'C'), video('u4', 'D', url: 'https://remote.example/videos/watch/u4')) do
      result = PeertubeImport.new(@conference, PLAYLIST).apply(
        'tube.example/u1' => '', 'tube.example/u2' => 'gone', 'tube.example/u3' => 'guid-2', 'remote.example/u4' => 'guid-1'
      )
      assert_equal 0, result.imported
      assert_equal 3, result.errors.size
    end
    assert_empty foreign.external_videos
  end

  test 'slugs taken by another conference get a prefix' do
    create(:event, slug: 'guid-1-slug')
    with_videos(video('u1', 'Instanz')) { PeertubeImport.new(@conference, PLAYLIST).apply('tube.example/u1' => 'guid-1') }
    assert_equal "#{@conference.acronym}-guid-1-slug", Event.find_by!(guid: 'guid-1').slug
  end
end
