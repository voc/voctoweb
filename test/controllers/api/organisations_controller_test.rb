require 'test_helper'

class Api::OrganisationsControllerTest < ActionController::TestCase
  setup do
    @key = create(:api_key)
    @organisation = create(:organisation, name: 'Chaos Computer Club', wikidata_id: 'Q206345')
  end

  test 'should list organisations' do
    get 'index', format: :json, params: { api_key: @key.key }
    assert_response :success
    organisations = JSON.parse(response.body)
    assert_equal ['Chaos Computer Club'], organisations.map { |o| o['name'] }
    assert_equal @organisation.url, organisations.first.fetch('url')
    assert_equal api_organisation_url(@organisation, format: :json), organisations.first.fetch('api_url')
  end

  test 'should find organisation by wikidata id' do
    create(:organisation)
    get 'index', format: :json, params: { api_key: @key.key, wikidata_id: 'Q206345' }
    assert_response :success
    assert_equal [@organisation.id], JSON.parse(response.body).map { |o| o['id'] }
  end

  test 'should find organisation by slug' do
    create(:organisation)
    get 'index', format: :json, params: { api_key: @key.key, slug: 'chaos-computer-club' }
    assert_response :success
    assert_equal [@organisation.id], JSON.parse(response.body).map { |o| o['id'] }
  end

  test 'should create organisation' do
    assert_difference('Organisation.count') do
      post 'create', format: :json, params: {
        api_key: @key.key,
        organisation: {
          name: 'Chaos Computer Club Wien', slug: 'c3w', wikidata_id: 'Q1069547',
          metadata: { type: 'association', ccc_regional: 'erfa', fediverse: ['@c3w@chaos.social'], charitable: nil }
        }
      }, as: :json
    end
    assert_response :created
    body = JSON.parse(response.body)
    assert_equal 'c3w', body['slug']
    assert_equal 'Q1069547', body['wikidata_id']
    assert_equal({ 'type' => 'association', 'ccc_regional' => 'erfa', 'fediverse' => ['@c3w@chaos.social'], 'charitable' => nil }, body['metadata'])
  end

  test 'should reject invalid slug' do
    post 'create', format: :json, params: { api_key: @key.key, organisation: { name: 'Entropia', slug: 'Entropia e.V.' } }
    assert_response :unprocessable_entity
    assert JSON.parse(response.body).key?('slug')
  end

  test 'should not create duplicate organisation' do
    assert_no_difference('Organisation.count') do
      post 'create', format: :json, params: { api_key: @key.key, organisation: { name: 'Chaos Computer Club' } }
    end
    assert_response :unprocessable_entity
  end

  test 'should update organisation' do
    patch 'update', format: :json, params: { api_key: @key.key, id: @organisation.id, organisation: { url: 'https://www.ccc.de' } }
    assert_response :success
    assert_equal 'https://www.ccc.de', @organisation.reload.url
  end

  test 'should clear fields with null' do
    @organisation.update!(metadata: { 'country' => 'DE' })
    patch 'update', format: :json, params: { api_key: @key.key, id: @organisation.id, organisation: { url: nil, wikidata_id: nil, metadata: nil } }, as: :json
    assert_response :success
    @organisation.reload
    assert_nil @organisation.url
    assert_nil @organisation.wikidata_id
    assert_equal({}, @organisation.metadata)
  end

  test 'should keep conferences when deleting organisation' do
    conference = create(:conference, organizers: [@organisation])
    delete 'destroy', format: :json, params: { api_key: @key.key, id: @organisation.id }
    assert_response :no_content
    assert_empty conference.reload.organizers
  end
end
