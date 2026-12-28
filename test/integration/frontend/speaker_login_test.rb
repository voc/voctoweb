require 'test_helper'
require 'minitest/mock'

class SpeakerLoginTest < ActionDispatch::IntegrationTest
  setup do
    @login_env = ENV.fetch('SPEAKER_LOGIN', nil)
    ENV['SPEAKER_LOGIN'] = 'true'
    Rails.cache.clear
    @person = Person.create!(name: 'Alice', description: 'old')
    @requests = []
  end

  teardown { ENV['SPEAKER_LOGIN'] = @login_env }

  # A server with the Mastodon API
  def fediverse(username: 'alice', **answers)
    answers = {
      '/.well-known/webfinger' => { 'links' => [{ 'rel' => 'self', 'type' => 'application/activity+json', 'href' => 'https://social.example/users/alice' }] },
      '/api/v1/apps' => { 'client_id' => 'id', 'client_secret' => 'secret' },
      '/oauth/token' => { 'access_token' => 'token' },
      '/oauth/revoke' => {},
      '/api/v1/accounts/verify_credentials' => { 'username' => username, 'acct' => 'admin@chaos.social', 'url' => 'https://chaos.social/@admin', 'display_name' => 'Alice A.' }
    }.merge(answers)
    answer = lambda do |host, path, params = {}, **options|
      @requests << [host, path, params.merge(options)]
      answers[path] || raise(PublicHttp::Error, 'not found')
    end
    PublicHttp.stub(:get_json, answer) { PublicHttp.stub(:post_json, answer) { yield } }
  end

  def login_fediverse(handle = '@alice@example.org', **answers)
    fediverse(**answers) do
      post '/login/fediverse', params: { handle: handle }
      state = Rack::Utils.parse_query(URI(response.location).query)['state']
      get '/login/fediverse/callback', params: { code: 'code', state: state }
    end
  end

  def login_email(address = 'alice@example.org')
    post '/login/email', params: { email: address }
    token = ActionMailer::Base.deliveries.last.body.to_s[/token=([\w-]+)/, 1]
    post '/login/confirm', params: { token: token }
    token
  end

  def user = User.sole

  test 'is off by default' do
    ENV['SPEAKER_LOGIN'] = nil
    get '/login'
    assert_response :not_found
  end

  test 'fediverse login' do
    fediverse do
      post '/login/fediverse', params: { handle: '@alice@example.org' }
      location = URI(response.location)
      assert_equal %w[https social.example /oauth/authorize], [location.scheme, location.host, location.path]
      query = Rack::Utils.parse_query(location.query)
      get '/login/fediverse/callback', params: { code: 'code', state: query['state'] }
      verifier = @requests.find { |_, path| path == '/oauth/token' }.last[:code_verifier]
      assert_equal query['code_challenge'], Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false)
    end
    assert_redirected_to '/account'
    # only the username is taken from the answer, not another server's account
    assert_equal ['alice@social.example'], user.identities.pluck(:uid)
    assert_includes @requests.map(&:second), '/oauth/revoke'

    get '/account'
    assert_response :success
    assert_equal 'no-store', response.headers['Cache-Control']
    post '/account/logout'
    get '/account'
    assert_redirected_to '/login'
    login_fediverse
    assert_equal 1, User.count
    assert_equal 1, @requests.count { |_, path| path == '/api/v1/apps' }
  end

  test 'fediverse login needs the state it was started with' do
    fediverse do
      get '/login/fediverse/callback', params: { code: 'code', state: '' }
      assert_redirected_to '/login'
      post '/login/fediverse', params: { handle: 'social.example' }
      get '/login/fediverse/callback', params: { code: 'code', state: 'wrong' }
      assert_redirected_to '/login'
    end
    assert_equal 0, User.count
  end

  test 'fediverse login with broken servers' do
    login_fediverse(username: 'admin@chaos.social')
    assert_redirected_to '/login'
    fediverse('/api/v1/apps' => {}) { post '/login/fediverse', params: { handle: 'other.example' } }
    assert_redirected_to '/login'
    post '/login/fediverse', params: { handle: 'http://localhost:3000' }
    assert_redirected_to '/login'
    assert_equal 0, User.count
  end

  test 'mail login works once' do
    token = login_email('Alice@Example.org')
    assert_redirected_to '/account'
    assert_equal ['alice@example.org'], user.identities.pluck(:uid)
    refute_equal token, LoginToken.last.digest
    post '/account/logout'
    post '/login/confirm', params: { token: token }
    assert_redirected_to '/login'
    get '/login/confirm', params: { token: token }
    assert_redirected_to '/login'
  end

  test 'opening the mail link neither logs in nor uses up the token' do
    post '/login/email', params: { email: 'alice@example.org' }
    token = ActionMailer::Base.deliveries.last.body.to_s[/token=([\w-]+)/, 1]
    2.times { get '/login/confirm', params: { token: token } }
    assert_response :success
    assert_equal 0, User.count
    travel 31.minutes
    post '/login/confirm', params: { token: token }
    assert_redirected_to '/login'
    assert_equal 0, User.count
  end

  test 'limits mails per address, and rejects bad ones' do
    assert_difference('ActionMailer::Base.deliveries.size', LoginToken::MAX_PER_HOUR) do
      (LoginToken::MAX_PER_HOUR + 2).times { post '/login/email', params: { email: 'alice@example.org' } }
    end
    assert_no_difference('ActionMailer::Base.deliveries.size') do
      ['x', '', "a@b.example\nBcc: c@d.example", 'a@b.example,c@d.example'].each { |email| post '/login/email', params: { email: email } }
    end
  end

  test 'limits login attempts' do
    21.times { post '/login/confirm', params: { token: 'guess' } }
    assert_equal 'Too many attempts, please wait a few minutes', flash[:alert]
  end

  test 'several logins for one account' do
    login_email
    login_fediverse
    assert_equal %w[email fediverse], user.identities.pluck(:provider).sort
    delete "/account/identities/#{user.identities.email.sole.id}"
    delete "/account/identities/#{user.identities.fediverse.sole.id}"
    assert_equal ['fediverse'], user.identities.pluck(:provider)

    # somebody else's login is not taken over
    post '/account/logout'
    login_email('bob@example.org')
    login_fediverse
    assert_equal 2, User.count
    assert_match 'already belongs to another account', flash[:alert]
  end

  test 'claims a profile with a known fediverse account' do
    @person.links.create!(url: 'https://social.example/@alice', name: 'Fediverse', link_type: 'ACTIVITYPUB')
    Person.create!(name: 'Friend').links.create!(url: 'https://social.example/@alice', name: 'My friend', link_type: 'WEB')
    Person.create!(name: 'Alicia').links.create!(url: 'https://social.example/@alice2', name: 'x', link_type: 'ACTIVITYPUB')
    login_fediverse
    assert_equal [@person], user.claimable_people
    get '/account'
    assert_match 'Is this you?', response.body
    post "/account/profiles/#{@person.id}/claim"
    assert_equal [%w[granted identity]], user.person_accesses.pluck(:state, :granted_via)
    get "/account/profiles/#{@person.id}/edit"
    assert_response :success
  end

  test 'claims a profile with a known address' do
    @person.update!(email: 'Alice@example.org')
    login_email
    post "/account/profiles/#{@person.id}/claim"
    assert user.person_accesses.sole.granted?
  end

  test 'other claims need an admin' do
    login_email
    get '/account', params: { q: 'ali' }
    assert_match "/account/profiles/#{@person.id}/claim", response.body
    post "/account/profiles/#{@person.id}/claim", params: { message: 'see my page' }
    access = user.person_accesses.sole
    assert access.pending?
    get '/account'
    assert_response :success
    assert_unmanageable @person

    admin = create(:admin_user)
    post '/admin/login', params: { admin_user: { email: admin.email, password: 'admin123' } }
    get '/admin/person_accesses'
    assert_match 'see my page', response.body
    ["/admin/users", "/admin/users/#{user.id}", "/admin/people/#{@person.id}", '/admin/dashboard'].each do |path|
      get path
      assert_response :success, path
    end
    post "/admin/person_accesses/#{access.id}/grant"
    get "/account/profiles/#{@person.id}/edit"
    assert_response :success

    post "/admin/person_accesses/#{access.id}/reject"
    assert_unmanageable @person
    post "/account/profiles/#{@person.id}/claim"
    assert access.reload.rejected?
  end

  def assert_unmanageable(person)
    get "/account/profiles/#{person.id}/edit"
    assert_response :not_found
    patch "/account/profiles/#{person.id}", params: { person: { description: 'hacked' } }
    assert_response :not_found
    post "/account/profiles/#{person.id}/import"
    assert_response :not_found
    assert_equal 'old', person.reload.description
  end

  def manage(*people)
    login_email
    people.each { |person| user.person_accesses.create!(person: person, state: 'granted') }
  end

  test 'edits only own profiles' do
    other = Person.create!(name: 'Other', description: 'old')
    foreign = other.links.create!(url: 'https://other.example/', name: 'x', link_type: 'WEB')
    manage @person
    patch "/account/profiles/#{@person.id}", params: { person: {
      public_name: 'Al', description: 'new', name: 'Renamed', email: 'evil@example.org',
      links_attributes: { 0 => { url: 'https://alice.example/', name: 'Site', link_type: 'WEB' } }
    } }
    @person.reload
    assert_equal ['Alice', 'Al', 'new', nil, ['https://alice.example/']],
                 [@person.name, @person.public_name, @person.description, @person.email, @person.links.pluck(:url)]

    patch "/account/profiles/#{@person.id}", params: { person: { links_attributes: { 0 => { id: foreign.id, url: 'https://evil.example/' } } } }
    assert_response :not_found
    patch "/account/profiles/#{@person.id}", params: { person: { links_attributes: { 0 => { url: 'javascript:alert(1)//http://x', name: 'x' } } } }
    assert_response :unprocessable_entity
    assert_equal 'https://other.example/', foreign.reload.url
    assert_unmanageable other
  end

  test 'imports an export of the hub' do
    manage @person
    export = { format: 'hub-public-profile', version: 1, name: 'Stage', biography: 'Bio', pronouns: '', addresses: [], image: nil,
               links: [{ type: 'WEB', name: 'Site', link: 'https://a.example/' }, { type: 'NEW', name: '', link: 'https://b.example/' }] }
    2.times { import(export.to_json) }
    @person.reload
    assert_equal ['Alice', 'Stage', 'Bio', 2], [@person.name, @person.public_name, @person.description, @person.links.count]

    ['no json', '[]', '{}', export.merge(version: 2).to_json, "\xff", export.merge(name: 'Bad', links: [{ link: 'javascript:x' }]).to_json].each do |file|
      import(file)
      assert flash[:alert], file.inspect
    end
    assert_equal 'Stage', @person.reload.public_name
  end

  def import(content)
    file = Rack::Test::UploadedFile.new(StringIO.new(content), 'application/json', original_filename: 'export.json')
    post "/account/profiles/#{@person.id}/import", params: { file: file }
  end

  test 'merges only own profiles' do
    second = Person.create!(name: 'Alice B')
    foreign = Person.create!(name: 'Foreign')
    manage @person, second
    post "/account/profiles/#{@person.id}/merge", params: { other_id: foreign.id }
    assert_response :not_found
    post "/account/profiles/#{@person.id}/merge", params: { other_id: second.id }
    assert_equal [foreign, @person].map(&:id).sort, Person.pluck(:id).sort
    assert_equal [@person], user.people.to_a
  end

  test 'imports do not overwrite managed profiles' do
    guid = '11111111-1111-4111-8111-111111111111'
    @person.person_identifiers.create!(guid: guid, source: 'schedule')
    event = create(:event)
    event.conference.update!(schedule_state: 'downloaded', schedule_xml: { schedule: {
      events: [{ guid: event.guid, title: 'x', participants: [{ guid: guid, name: 'Alice', role: 'SPEAKER' }] }],
      persons: [{ guid: guid, name: 'Alice', biography: 'imported' }]
    } }.to_json)
    PersonImportWorker.new.perform(event.conference.id)
    assert_equal 'imported', @person.reload.description

    @person.update!(description: 'mine')
    manage @person
    PersonImportWorker.new.perform(event.conference.id)
    assert_equal 'mine', @person.reload.description
  end

  test 'deleting the account keeps the profile' do
    manage @person
    delete '/account'
    assert_equal [0, 0, 0], [User.count, UserIdentity.count, PersonAccess.count]
    assert Person.exists?(@person.id)
    get '/account'
    assert_redirected_to '/login'
  end
end
