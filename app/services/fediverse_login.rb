# frozen_string_literal: true

# OAuth login with any server which has the Mastodon API, e.g. Mastodon,
# GoToSocial, Pleroma or Akkoma. We register as client on first use.
class FediverseLogin
  class Error < StandardError; end

  SCOPE = 'read:accounts'
  ACTIVITYPUB = ['application/activity+json', 'application/ld+json; profile="https://www.w3.org/ns/activitystreams"'].freeze

  Flow = Struct.new(:host, :state, :verifier, keyword_init: true)

  def initialize(redirect_uri)
    @redirect_uri = redirect_uri
  end

  # @param input [String] handle, profile URL or server
  # @return [Array] the URL to send the visitor to, and the Flow to keep in the session
  def start(input)
    username, domain = FediverseAccount.parse(input)
    raise Error, 'Please enter your handle, e.g. @alice@chaos.social' unless domain

    host = username ? profile_host(username, domain) : domain
    flow = Flow.new(host: host, state: SecureRandom.urlsafe_base64(32), verifier: SecureRandom.urlsafe_base64(48))
    query = {
      response_type: 'code', client_id: registration(host).client_id, redirect_uri: @redirect_uri, scope: SCOPE,
      state: flow.state, code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(flow.verifier), padding: false),
      code_challenge_method: 'S256'
    }
    ["https://#{host}/oauth/authorize?#{query.to_query}", flow]
  rescue PublicHttp::Error => e
    Rails.logger.info "fediverse login: #{e.message}"
    raise Error, "Could not start the login with #{host || domain}. It has to be a server with the Mastodon API."
  end

  # @return [Array] account as username@host, and the display name
  def finish(flow, code)
    client = registration(flow.host)
    credentials = { client_id: client.client_id, client_secret: client.client_secret }
    token = PublicHttp.post_json(flow.host, '/oauth/token', credentials.merge(
      grant_type: 'authorization_code', code: code, redirect_uri: @redirect_uri, scope: SCOPE, code_verifier: flow.verifier
    ))['access_token']
    raise Error, "#{flow.host} did not confirm the login" if token.blank?

    account = PublicHttp.get_json(flow.host, '/api/v1/accounts/verify_credentials', token: token)
    revoke(flow.host, credentials, token)

    # A server can only speak for its own accounts, so nothing but the
    # username is taken from its answer.
    username = account['username'].to_s
    raise Error, "#{flow.host} returned no account" unless username.match?(/\A#{FediverseAccount::USERNAME}\z/)

    ["#{username}@#{flow.host}".downcase, account['display_name'].presence || username]
  rescue PublicHttp::Error => e
    Rails.logger.info "fediverse login: #{e.message}"
    # the server might have forgotten us, register again next time
    FediverseInstance.where(host: flow.host).delete_all
    raise Error, "The login with #{flow.host} failed, please try again"
  end

  private

  # The handle's domain may only point to the server, e.g. @alice@example.org on social.example.org
  def profile_host(username, domain)
    data = PublicHttp.get_json(domain, '/.well-known/webfinger', params: { resource: "acct:#{username}@#{domain}" })
    link = Array(data['links']).find { |item| item.is_a?(Hash) && item['rel'] == 'self' && ACTIVITYPUB.include?(item['type']) }
    host = URI.parse(link['href'].to_s).host.to_s.downcase if link
    host&.match?(/\A#{FediverseAccount::HOST}\z/) ? host : domain
  rescue PublicHttp::Error, URI::InvalidURIError
    domain
  end

  def registration(host)
    instance = FediverseInstance.find_or_initialize_by(host: host)
    return instance if instance.persisted? && instance.redirect_uri == @redirect_uri

    app = PublicHttp.post_json(host, '/api/v1/apps', {
      client_name: Settings.frontend_host, redirect_uris: @redirect_uri, scopes: SCOPE, website: Settings.frontend_url
    })
    raise PublicHttp::Error, "#{host} did not register us" if app['client_id'].blank? || app['client_secret'].blank?

    instance.update!(client_id: app['client_id'], client_secret: app['client_secret'], redirect_uri: @redirect_uri)
    instance
  end

  # We only wanted to know who it is
  def revoke(host, credentials, token)
    PublicHttp.post_json(host, '/oauth/revoke', credentials.merge(token: token))
  rescue PublicHttp::Error => e
    Rails.logger.info "fediverse login: could not revoke token: #{e.message}"
  end
end
