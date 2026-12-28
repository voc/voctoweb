require 'test_helper'

class ScheduleVideoImportTest < ActiveSupport::TestCase
  setup do
    @conference = create(:conference, schedule_xml: schedule(talk('guid-1', 'https://video.example/1.av1.webm', 'https://video.example/1.mp4', 'https://video.example/1.vtt', 'https://chat.example/room'),
                                                             talk('guid-2', 'https://chat.example/room')))
  end

  def schedule(*talks)
    %(<schedule><day date="2026-01-31"><room name="Janson">#{talks.join}</room></day></schedule>)
  end

  def talk(guid, *links)
    <<~XML
      <event guid="#{guid}"><date>2026-01-31T09:30:00+01:00</date><start>09:30</start><duration>00:20</duration>
        <slug>slug-#{guid}</slug><title>Talk #{guid}</title><language>en</language><persons><person>Alice</person></persons>
        <links>#{links.map { |link| "<link href=\"#{link}\">label</link>" }.join}</links></event>
    XML
  end

  def import
    ScheduleVideoImport.new(@conference)
  end

  test 'names the hosts to enable first' do
    assert_empty import.talks
    assert_equal ['video.example'], import.missing_hosts
    assert_equal 0, import.run.imported
  end

  test 'imports talks with videos' do
    create(:external_video_host, host: 'video.example')
    assert_empty import.missing_hosts
    assert_no_difference('Feed::FolderWorker.jobs.size') { assert_equal 1, import.run.imported }

    event = @conference.events.sole
    assert_equal ['guid-1', 'slug-guid-1', 1200, '2026-01-31'], [event.guid, event.slug, event.duration, event.release_date.to_date.iso8601]
    video = event.external_videos.sole
    assert_equal 'https://video.example/1.mp4', video.url
    assert_equal %w[video/webm video/mp4 text/vtt], video.files.pluck('mime_type')
    assert_equal 2, video.playable_files.size
    assert_equal 1, @conference.reload.downloaded_events_count
  end

  test 'importing again updates files and leaves everything else alone' do
    create(:external_video_host, host: 'video.example')
    import.run
    event = @conference.events.sole
    event.update!(title: 'Edited')
    updated_at = event.reload.updated_at
    import.run
    assert_equal updated_at, event.reload.updated_at

    @conference.update!(schedule_xml: schedule(talk('guid-1', 'https://video.example/new.mp4')))
    import.run
    assert_equal 'https://video.example/new.mp4', event.external_videos.sole.url
    assert_equal 'Edited', event.reload.title
  end

  test 'ignores plain http and other schemes' do
    create(:external_video_host, host: 'video.example')
    @conference.update!(schedule_xml: schedule(talk('guid-1', 'http://video.example/1.mp4', 'javascript:x.mp4')))
    assert_empty import.talks
  end

  test 'conferences without a schedule have nothing to import' do
    assert_empty ScheduleVideoImport.new(create(:conference)).talks
  end
end
