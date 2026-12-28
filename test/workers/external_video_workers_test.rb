require 'test_helper'
require 'minitest/mock'

class ExternalVideoWorkersTest < ActiveSupport::TestCase
  PNG = "\x89PNG\r\n\x1a\n".b + 'image'

  setup do
    create(:external_video_host)
    @video = create(:external_video)
  end

  def response(code, body = '', content_type = 'image/png')
    ExternalHttp::Response.new(code: code, body: body, content_type: content_type)
  end

  def check(result)
    ExternalHttp.stub(:get, result) { ExternalVideoCheckWorker.new.perform(@video.id) }
    @video.reload
  end

  test 'stores the preview image' do
    ExternalHttp.stub(:get, response(200, PNG)) do
      ExternalVideoPreviewWorker.new.perform(@video.id, 'https://tube.example/a.png')
    end
    assert_equal PNG, @video.reload.preview.data
    assert @video.preview_digest.present?
  end

  test 'does not store anything but images, whatever the server claims' do
    ExternalHttp.stub(:get, response(200, '<svg xmlns="http://www.w3.org/2000/svg"/>')) do
      ExternalVideoPreviewWorker.new.perform(@video.id, 'https://tube.example/a.png')
    end
    assert_nil @video.reload.preview
  end

  test 'does not fetch previews from other hosts' do
    ExternalHttp.stub(:get, ->(*) { flunk }) do
      ExternalVideoPreviewWorker.new.perform(@video.id, 'https://internal.example/a.png')
    end
  end

  test 'hides a video after two failed checks and shows it again' do
    assert check(response(404)).available?
    refute check(response(404)).available?
    assert check(response(200, { privacy: { id: 1 } }.to_json)).available?
  end

  test 'a video turned private counts as gone' do
    2.times { check(response(200, { privacy: { id: 3 } }.to_json)) }
    refute @video.available?
  end

  test 'an unreachable host does not hide the video' do
    3.times { check(->(*, **) { raise ExternalHttp::Error, 'timeout' }) }
    3.times { check(response(502)) }
    assert @video.available?
    assert_equal 0, @video.failed_checks
  end
end
