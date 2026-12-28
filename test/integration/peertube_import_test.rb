require 'test_helper'
require 'minitest/mock'

class PeertubeImportAdminTest < ActionDispatch::IntegrationTest
  setup do
    create(:external_video_host)
    @conference = create(:conference_with_recordings)
    @path = "/admin/conferences/#{@conference.id}/peertube_import"
    admin = create(:admin_user)
    post '/admin/login', params: { admin_user: { email: admin.email, password: 'admin123' } }
  end

  test 'preview and import' do
    data = { 'total' => 1, 'data' => [{ 'uuid' => 'u1', 'name' => 'Side Effect <b>mlp</b>', 'url' => 'https://tube.example/w/u1', 'publishedAt' => '2013-08-01' }] }
    get @path
    assert_response :success

    ExternalHttp.stub(:get_json, data) do
      get @path, params: { sources: 'https://tube.example/c/x' }
      assert_response :success
      assert_match 'Side Effect &lt;b&gt;', response.body
      assert_select 'select[name="mapping[tube.example/u1]"] option[value=testGUID]'

      post @path, params: { sources: 'https://tube.example/c/x', mapping: { 'tube.example/u1' => 'testGUID' } }
    end
    assert_redirected_to @path
    assert_equal 'testGUID', ExternalVideo.sole.event.guid
    assert_equal 'https://tube.example/c/x', @conference.reload.metadata['peertube_sources']
  end

  test 'shows errors' do
    get @path, params: { sources: 'https://other.example/c/x' }
    assert_response :success
    assert_match 'not on an enabled external video host', response.body
  end
end
