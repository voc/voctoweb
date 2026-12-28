require 'test_helper'

class ScheduleVideoImportAdminTest < ActionDispatch::IntegrationTest
  test 'reports why nothing can be imported' do
    conference = create(:conference_with_recordings)
    admin = create(:admin_user)
    post '/admin/login', params: { admin_user: { email: admin.email, password: 'admin123' } }
    get "/admin/conferences/#{conference.id}"
    assert_match 'Import videos linked in schedule', response.body

    post "/admin/conferences/#{conference.id}/import_schedule_videos"
    assert_match 'does not link to any video', flash[:error]

    conference.update!(schedule_xml: conference.schedule_xml.sub(/<links>\s*/, '<links><link href="https://video.example/1.mp4">MP4</link>'))
    post "/admin/conferences/#{conference.id}/import_schedule_videos"
    assert_match 'video.example', flash[:error]

    create(:external_video_host, host: 'video.example')
    assert_difference 'ScheduleVideoImportWorker.jobs.size', 1 do
      post "/admin/conferences/#{conference.id}/import_schedule_videos"
    end
  end
end
