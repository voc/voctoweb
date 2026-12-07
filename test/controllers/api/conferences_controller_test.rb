require 'test_helper'

class Api::ConferencesControllerTest < ActionController::TestCase
  setup do
    @key = create(:api_key)
    @conference = create(:conference, acronym: 'one')
  end

  test 'should list conferences' do
    get 'index', format: :json, params: { api_key: @key.key }
    assert_response :success
    assert JSON.parse(response.body)
  end

  test 'should create conference without schedule url' do
    assert_difference('Conference.count') do
      post 'create', format: :json, params: {
        conference: { acronym: 'congress', title: 'Chaos Communication Congress', slug: 'congress', conference_type: 'ConferenceSeries' },
        api_key: @key.key
      }
    end
    assert_response :created
    conference = Conference.find_by!(acronym: 'congress')
    assert conference.not_present?
    assert_equal 'congress', JSON.parse(response.body)['acronym']
  end

  test 'should find conference by acronym' do
    create(:conference)
    get 'index', format: :json, params: { api_key: @key.key, acronym: 'one' }
    assert_response :success
    assert_equal [@conference.id], JSON.parse(response.body).map { |c| c['id'] }
  end

  test 'should show conference by acronym' do
    get 'show', format: :json, params: { api_key: @key.key, id: 'one' }
    assert_response :success
    assert_equal @conference.id, JSON.parse(response.body)['id']
  end

  test 'should not resolve acronym starting with digits as id' do
    get 'show', format: :json, params: { api_key: @key.key, id: "#{@conference.id}c3" }
    assert_response :not_found
  end

  test 'should update conference by acronym' do
    patch 'update', format: :json, params: { api_key: @key.key, id: 'one', conference: { title: 'by acronym' } }
    assert_response :success
    assert_equal 'by acronym', @conference.reload.title
  end

  test 'should show full conference record' do
    parent = create(:conference, acronym: 'congress')
    organisation = create(:organisation, slug: 'ccc')
    @conference.update!(parent: parent, organizers: [organisation], conference_type: 'Conference', languages: %w[de en])
    get 'show', format: :json, params: { api_key: @key.key, id: @conference.id }
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 'one', body['acronym']
    assert_equal 'Conference', body['conference_type']
    assert_equal %w[de en], body['languages']
    assert_equal parent.id, body['parent_id']
    assert_equal 'congress', body['parent_acronym']
    assert_equal [organisation.id], body['organizer_ids']
    assert_equal ['ccc'], body['organizer_slugs']
  end

  test 'should update conference' do
    args = {
      conference: {
        logo: 'fake-logo',
        title: 'fake-title'
      },
      api_key: @key.key,
      id: @conference.id
    }
    patch 'update', format: :json, params: args
    assert_response :success
    @conference.reload
    assert_equal 'fake-logo', @conference.logo
    assert_equal 'fake-title', @conference.title
  end

  test 'should update conference metadata and organizers' do
    organisation = create(:organisation)
    args = {
      conference: {
        conference_type: 'Conference',
        starts_at: '2026-12-27T10:00:00+01:00',
        ends_at: '2026-12-30T18:00:00+01:00',
        languages: %w[de en],
        organizer_ids: [organisation.id]
      },
      api_key: @key.key,
      id: @conference.id
    }
    patch 'update', format: :json, params: args
    assert_response :success
    @conference.reload
    assert_equal 'Conference', @conference.conference_type
    assert_equal %w[de en], @conference.languages
    assert_equal [organisation], @conference.organizers
  end

  test 'should set parent and organizers by acronym and slug' do
    parent = create(:conference, acronym: 'congress')
    organisation = create(:organisation, slug: 'ccc')
    patch 'update', format: :json, params: {
      conference: { parent_acronym: 'congress', organizer_slugs: ['ccc'] }, api_key: @key.key, id: @conference.id
    }
    assert_response :success
    @conference.reload
    assert_equal parent, @conference.parent
    assert_equal [organisation], @conference.organizers
  end

  test 'should discard blank entries in conference languages' do
    @conference.update!(languages: ['', 'de'])
    assert_equal ['de'], @conference.reload.languages

    @conference.update!(languages: [''])
    assert_empty @conference.reload.languages
  end

  test 'should reject unknown parent acronym' do
    patch 'update', format: :json, params: { conference: { parent_acronym: 'nope' }, api_key: @key.key, id: @conference.id }
    assert_response :unprocessable_entity
  end

  test 'should reject a cycle through conference ancestors' do
    child = create(:conference, parent: @conference)
    grandchild = create(:conference, parent: child)

    patch 'update', format: :json, params: {
      conference: { parent_id: grandchild.id }, api_key: @key.key, id: @conference.id
    }

    assert_response :unprocessable_entity
    assert JSON.parse(response.body).key?('parent')
    assert_nil @conference.reload.parent_id
  end

  test 'should reject unknown conference type' do
    patch 'update', format: :json, params: { conference: { conference_type: 'Party' }, api_key: @key.key, id: @conference.id }
    assert_response :unprocessable_entity
  end

  test 'should clear fields with null' do
    @conference.update!(languages: %w[de], organizers: [create(:organisation)], starts_at: Time.current)
    patch 'update', format: :json, params: {
      conference: { languages: nil, organizer_ids: nil, starts_at: nil }, api_key: @key.key, id: @conference.id
    }, as: :json
    assert_response :success
    @conference.reload
    assert_equal [], @conference.languages
    assert_empty @conference.organizers
    assert_nil @conference.starts_at
  end
end
