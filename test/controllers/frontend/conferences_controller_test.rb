require 'test_helper'

module Frontend
  class ConferencesControllerTest < ActionController::TestCase
    test 'should redirect if slug is not found' do
      get :browse
      assert_response :redirect
    end

    test 'should get browse for slug' do
      create :conference, slug: 'a/b/c', downloaded_events_count: 1
      create :conference, slug: 'a/e', downloaded_events_count: 1
      get :browse, params: { slug: 'a' }
      assert_response :success
      assert_template :browse
      get :browse, params: { slug: 'a/e' }
      assert_template :show
    end

    test 'should access conference via acronym' do
      create :conference, acronym: 'frabcon'
      get :show, params: { acronym: 'frabcon' }
      assert_response :success
      assert_template :show
      assert assigns(:conference)
    end

    test 'should filter conference events by language' do
      conference = create :conference, acronym: 'langcon'
      german = create :event, conference: conference, original_language: 'deu', tags: ['day1']
      translated = create :event, conference: conference, original_language: 'deu'
      create :recording, event: translated, language: 'deu-eng', html5: false
      english = create :event, conference: conference, original_language: 'eng', tags: ['day1']

      {
        {} => [german, translated, english],
        { lang: 'eng' } => [translated, english],
        { lang: 'eng', via: 'original' } => [english],
        { lang: 'eng', via: 'translation' } => [translated],
        { lang: 'eng', via: 'bogus' } => [translated, english],
        { lang: 'eng', tag: 'day1' } => [english],
        { lang: 'bogus' } => [german, translated, english],
        { lang: ['eng'] } => [german, translated, english],
        { lang: 'fra' } => []
      }.each do |query, expected|
        get :show, params: { acronym: 'langcon', **query }
        assert_response :success
        assert_equal expected.map(&:id).sort, assigns(:events).map(&:id).sort, query.inspect
      end
      assert_select '.no-events'
    end

    test 'should keep tag and sorting when filtering by language' do
      conference = create :conference, acronym: 'langcon'
      create :event, conference: conference, original_language: 'deu', tags: ['day1']
      create :event, conference: conference, original_language: 'eng', tags: ['day1']

      get :show, params: { acronym: 'langcon', tag: 'day1', sort: 'name', lang: 'deu', via: 'original' }
      assert_select '#language-filter input[name=tag][value=day1]'
      assert_select '#language-filter input[name=sort][value=name]'
      assert_select '#filter-lang option[selected][value=deu]'
      assert_select '#filter-via option[selected][value=original]'
      assert_select '#sorting a[href*="lang=deu"][href*="via=original"]', 4
    end

    test 'should hide language filter for monolingual conferences' do
      conference = create :conference, acronym: 'langcon'
      create :event, conference: conference, original_language: 'eng'
      get :show, params: { acronym: 'langcon' }
      assert_select '#language-filter', 0
    end
  end
end
