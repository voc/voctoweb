require 'test_helper'

module Frontend
  class EventsControllerTest < ActionController::TestCase
    def setup
      @conference = create :conference, slug: '123'
      @event = create :event, conference: @conference, slug: 'abc'
      @recording = create :recording, event: @event, filename: 'abc', mime_type: 'video/mp4', language: 'eng'
    end

    test 'should get show with slug' do
      get :show, params: { slug: @event.slug }
      assert_response :success
      assert_equal @event.id, assigns(:event).id
    end

    test 'should get show' do
      get :show, params: { slug: 'abc' }
      assert_response :success
    end

    test 'should render global event notes as dismissible notice' do
      @conference.update!(global_event_notes: 'first notes')
      get :show, params: { slug: 'abc' }
      assert_response :success
      assert_select ".conference--global-event-notes[data-notice-key='#{@conference.acronym}']", /first notes/ do
        assert_select 'button.close[data-dismiss=alert]'
      end
      version = css_select('.conference--global-event-notes').first['data-notice-version']
      assert version.present?

      @conference.update!(global_event_notes: 'changed notes')
      get :show, params: { slug: 'abc' }
      assert_not_equal version, css_select('.conference--global-event-notes').first['data-notice-version']
    end

    test 'should get oembed' do
      get :oembed, params: { slug: 'abc' }
      assert_response :success
      get :oembed, params: { slug: 'abc', width: 12, height: 13 }
      assert_equal "12", assigns(:width)
    end

    test 'should get postroll' do
      other_event = create :event, conference: @conference, slug: 'efg'
      get :postroll, params: { slug: 'abc' }
      assert_response :success
    end
  end
end
