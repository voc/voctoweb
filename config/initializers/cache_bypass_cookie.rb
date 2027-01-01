# Signed cookie which tells the nginx in front of the app that this visitor is a
# logged-in admin, so it can skip its page cache. It only grants a cache bypass,
# never a login.
#
# Format: "<md5>.<expires>", verified by nginx with ngx_http_secure_link_module:
#
#   secure_link_md5 "$secure_link_expires <secret>";
#
# Disabled unless CACHE_BYPASS_SECRET is set.
module CacheBypassCookie
  NAME = :media_cache_bypass
  TTL = 12.hours

  def self.secret
    ENV['CACHE_BYPASS_SECRET'].presence
  end

  # nginx expects base64url without padding. The separator is a dot, because
  # Rails would escape a comma in the cookie value and nginx doesn't decode it.
  def self.value(expires)
    digest = Digest::MD5.digest("#{expires.to_i} #{secret}")
    "#{Base64.urlsafe_encode64(digest, padding: false)}.#{expires.to_i}"
  end

  def self.set(cookies)
    return unless secret

    expires = TTL.from_now
    cookies[NAME] = {
      value: value(expires),
      expires: expires,
      httponly: true,
      secure: Rails.env.production?,
      same_site: :lax
    }
  end
end

# Runs on login and whenever the admin is loaded from the session, so the expiry
# is extended with every request that reaches Rails.
Warden::Manager.after_set_user(scope: :admin_user) do |_user, warden, _options|
  CacheBypassCookie.set(warden.request.cookie_jar)
end

Warden::Manager.before_logout(scope: :admin_user) do |_user, warden, _options|
  warden.request.cookie_jar.delete(CacheBypassCookie::NAME)
end
