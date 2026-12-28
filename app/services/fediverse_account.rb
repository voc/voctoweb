# frozen_string_literal: true

# Fediverse accounts as username@host, where host is the server the account's
# profile is on. This can differ from the domain of the handle.
module FediverseAccount
  USERNAME = /[a-z0-9_]+(?:[a-z0-9_.-]*[a-z0-9_]+)?/i
  HOST = /(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{0,61}[a-z0-9]/i

  module_function

  # @return [String, nil] username@host for a profile URL
  def from_url(url)
    uri = URI.parse(url.to_s)
    username = uri.path.to_s[%r{\A/(?:@|users/|u/|profile/)(#{USERNAME})/?\z}i, 1]
    "#{username}@#{uri.host}".downcase if username && uri.host
  rescue URI::InvalidURIError
    nil
  end

  # @return [Array, nil] username (nil if only a server was given) and domain
  def parse(input)
    text = input.to_s.strip
    if (account = from_url(text))
      return account.split('@')
    end

    text = text.sub(%r{\Ahttps?://}i, '').chomp('/')
    match = text.match(/\A(?:@?(#{USERNAME})@)?(#{HOST})\z/)
    [match[1]&.downcase, match[2].downcase] if match
  end
end
