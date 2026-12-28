require 'test_helper'

class ExternalVideoTest < ActiveSupport::TestCase
  test 'derives the embed url for the usual peertube urls' do
    %w[w videos/watch videos/embed].each do |path|
      video = create(:external_video, url: "https://tube.example/#{path}/kkGMgK9ZtnKfYAgnEtQxbv?start=1s")
      assert_equal 'https://tube.example/videos/embed/kkGMgK9ZtnKfYAgnEtQxbv', video.embed_url
    end
  end

  test 'rejects urls which are not plain https' do
    ['http://tube.example/w/a', 'javascript:alert(1)', 'https://user@tube.example/w/a', 'https://tube.example:8443/w/a'].each do |url|
      refute build(:external_video, url: url, embed_url: url).valid?, url
    end
  end

  test 'rejects embeds and files on a host the visitor is not asked about' do
    refute build(:external_video, embed_url: 'https://other.example/videos/embed/a').valid?
    refute build(:external_video, :files, files: [{ url: 'https://other.example/a.mp4', mime_type: 'video/mp4' }]).valid?
  end

  test 'needs a playable file' do
    assert build(:external_video, :files).valid?
    refute build(:external_video, :files, files: []).valid?
    refute build(:external_video, files_raw: '{broken').valid?
  end

  test 'is only embeddable from enabled hosts' do
    video = create(:external_video)
    refute video.embeddable?
    host = create(:external_video_host)
    assert ExternalVideo.find(video.id).embeddable?
    host.update!(enabled: false)
    refute ExternalVideo.find(video.id).embeddable?
  end

  test 'changing a host expires cached event pages' do
    video = create(:external_video)
    video.event.update_column(:updated_at, 1.day.ago)
    create(:external_video_host)
    assert_operator video.event.reload.updated_at, :>, 1.hour.ago
  end

  test 'makes the event and its conference visible' do
    event = create(:event)
    assert_equal 0, event.conference.reload.downloaded_events_count
    video = create(:external_video, event: event)
    assert_equal 1, event.conference.reload.downloaded_events_count
    assert_equal [event], Event.recorded_at(event.conference).to_a
    assert_equal 1800, event.reload.duration

    video.update!(failed_checks: ExternalVideo::MAX_FAILED_CHECKS)
    assert_equal 0, event.conference.reload.downloaded_events_count
    assert_empty Event.recorded_at(event.conference)
  end

  test 'counts events with several recordings and videos once' do
    event = create(:event_with_recordings)
    create(:external_video, event: event)
    assert_equal 1, event.conference.reload.downloaded_events_count
  end

  test 'own recordings win, otherwise the best available copy is first' do
    event = create(:event)
    second = create(:external_video, event: event, position: 2)
    first = create(:external_video, event: event, position: 1)
    assert_equal [first, second], event.reload.playable_external_videos

    first.update!(failed_checks: ExternalVideo::MAX_FAILED_CHECKS)
    assert_equal [second], event.reload.playable_external_videos

    create(:recording, event: event)
    assert_empty event.reload.playable_external_videos
  end

  test 'uses our copy of the preview image' do
    event = create(:event, thumb_filename: nil, poster_filename: nil)
    video = create(:external_video, event: event)
    assert_nil event.reload.poster_url
    video.store_preview('data', 'image/png')
    assert_equal "https://media.ccc.de/external-videos/#{video.id}/preview?v=#{video.preview_digest}", event.reload.poster_url
    assert_equal event.poster_url, event.thumb_url
  end
end
