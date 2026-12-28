require 'test_helper'

class ExternalVideosTest < ActionDispatch::IntegrationTest
  setup do
    create(:external_video_host, privacy_url: 'https://tube.example/privacy', data_recipients: 'cdn.example')
    @event = create(:event, thumb_filename: nil, poster_filename: nil)
    @video = create(:external_video, event: @event)
    @video.store_preview('data', 'image/png')
  end

  # anything a browser would load without a click
  def assert_nothing_loaded_from(host)
    css_select('iframe, img, script, video, source, track, link').each do |element|
      # links and metadata for others to follow are fine
      next if element.name == 'link' && element['rel'] != 'stylesheet' && element['rel'] != 'preconnect'

      refute_includes element.to_s, host
    end
    css_select('[style]').each { |element| refute_includes element['style'], host }
  end

  test 'event page asks before contacting the host' do
    get "/v/#{@event.slug}"
    assert_response :success
    assert_nothing_loaded_from 'tube.example'
    assert_select '.external-video[data-embeddable=true]', 1
    assert_select '.external-video [data-external-video=load]', 1
    assert_select '.external-video a[href="https://tube.example/privacy"]'
    assert_match 'cdn.example', response.body
    assert_select '.section-event-no-video', 0
  end

  test 'privacy policy and other recipients are optional' do
    ExternalVideoHost.update_all(privacy_url: nil, data_recipients: nil)
    get "/v/#{@event.slug}"
    assert_response :success
    assert_match 'Playing it sends your IP address to that host.', response.body
  end

  test 'embedded player asks as well' do
    get "/v/#{@event.slug}/oembed"
    assert_response :success
    assert_nothing_loaded_from 'tube.example'
    assert_select '[data-external-video=load]', 1
  end

  test 'videos on hosts which are not approved are only linked' do
    ExternalVideoHost.update_all(enabled: false)
    get "/v/#{@event.slug}"
    assert_select '[data-external-video=load]', 0
    assert_select ".external-video a[href='#{@video.url}']"
  end

  test 'offers further copies' do
    create(:external_video, event: @event, url: 'https://other.example/w/abc', position: 1)
    get "/v/#{@event.slug}"
    assert_select '.external-video', 2
    assert_select '.external-video[hidden]', 1
    assert_select '[data-external-video=switch]', text: 'Use the copy on other.example'
  end

  test 'conference page, start page and feeds cope with events without recordings' do
    ["/c/#{@event.conference.acronym}", '/', '/recent', "/b/#{@event.conference.slug}", "/v/#{@event.slug}/playlist"].each do |path|
      get path
      assert_response :success, path
    end
    get "/c/#{@event.conference.acronym}"
    assert_match @event.title, response.body
  end

  test 'serves the preview image' do
    get @video.preview_url
    assert_response :success
    assert_equal 'image/png', response.media_type
    assert_equal 'data', response.body
    assert_match 'public', response.headers['Cache-Control']
  end

  test 'oembed endpoint' do
    get '/public/oembed', params: { url: "http://www.example.com/v/#{@event.slug}" }
    assert_response :success
    assert_match "/v/#{@event.slug}/oembed", response.parsed_body['html']
  end

  test 'public api' do
    get "/public/events/#{@event.guid}"
    video = response.parsed_body['external_videos'].first
    assert_equal 'tube.example', video['host']
    assert_equal @video.embed_url, video['embed_url']
    assert_equal "https://media.ccc.de#{@video.preview_url}", video['preview_url']

    get "/public/conferences/#{@event.conference.acronym}"
    assert_equal [@event.guid], response.parsed_body['events'].pluck('guid')
  end

  test 'graphql' do
    create(:external_video_host, host: 'files.example')
    create(:external_video, :files, event: @event, position: 1)
    post '/graphql', params: { query: <<~GQL }
      { lecture(guid: "#{@event.guid}") { externalVideos { provider host embedUrl previewUrl files { url mimeType } } } }
    GQL
    peertube, file = response.parsed_body.dig('data', 'lecture', 'externalVideos')
    assert_equal ['peertube', 'tube.example', @video.embed_url], peertube.values_at('provider', 'host', 'embedUrl')
    assert_equal 'video/mp4', file['files'].first['mimeType']
  end

  test 'admin' do
    admin = create(:admin_user)
    post '/admin/login', params: { admin_user: { email: admin.email, password: 'admin123' } }
    ["/admin/external_videos", "/admin/external_videos/#{@video.id}", '/admin/external_videos/new',
     '/admin/external_video_hosts', '/admin/external_video_hosts/new', "/admin/events/#{@event.id}"].each do |path|
      get path
      assert_response :success, path
    end
    assert_difference 'ExternalVideo.count', 1 do
      post '/admin/external_videos', params: { external_video: {
        event_id: @event.id, provider: 'file', url: 'https://files.example/a.mp4', position: 3,
        files_raw: '[{"url": "https://files.example/a.mp4", "mime_type": "video/mp4"}]'
      } }
    end
  end
end
