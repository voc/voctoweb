require 'test_helper'

class PeopleAdminTest < ActionDispatch::IntegrationTest
  setup do
    admin = create(:admin_user)
    post '/admin/login', params: { admin_user: { email: admin.email, password: 'admin123' } }
    @person = Person.create!(name: 'Alice')
    @namesake = Person.create!(name: 'Alice')
  end

  test 'suggests people with the same name for merging' do
    get "/admin/people/#{@person.id}"
    assert_response :success
    assert_select "a[href='/admin/people/#{@person.id}/merge?target=#{@namesake.id}']"

    get "/admin/people/#{@person.id}/merge", params: { target: @namesake.id }
    assert_select "option[selected][value='#{@namesake.id}']"

    post "/admin/people/#{@person.id}/do_merge", params: { target_person_id: @namesake.id }
    assert_equal 'Merged “Alice” into “Alice”.', flash[:notice]
    assert_equal [@namesake], Person.all.to_a
  end

  test 'conference and import preview' do
    conference = create(:conference_with_recordings)
    event = conference.events.first
    conference.update!(schedule_url: 'https://hub.example/schedule.v2.json', schedule_xml: {
      schedule: { events: [{ guid: event.guid, title: 'New title', flags: ['DO_NOT_RECORD'], participants: [{ guid: 'a', name: 'Alice', role: 'SPEAKER' }] }] }
    }.to_json)
    get "/admin/conferences/#{conference.id}"
    assert_response :success
    get "/admin/conferences/#{conference.id}/schedule_import_preview"
    assert_response :success
    assert_match 'not to record these events', response.body
    assert_match '2 persons with this name', response.body.gsub('people', 'persons')
    get "/admin/events/#{event.id}"
    assert_response :success
  end
end
