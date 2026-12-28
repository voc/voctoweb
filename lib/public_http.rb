# frozen_string_literal: true

require 'net/http'
require 'resolv'

# Requests to servers a visitor named. Only https to public addresses, without
# redirects, and with limits for time and size.
module PublicHttp
  class Error < StandardError; end

  TIMEOUT = 5
  MAX_SIZE = 256 * 1024

  # everything which is not on the public internet
  BLOCKED = %w[
    0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24 192.0.2.0/24
    192.88.99.0/24 192.168.0.0/16 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24 224.0.0.0/4 240.0.0.0/4
  ].map { |range| IPAddr.new(range) }.freeze
  # global unicast, without ranges which embed or tunnel to IPv4 addresses
  PUBLIC_IPV6 = IPAddr.new('2000::/3')
  BLOCKED_IPV6 = %w[2001::/23 2001:db8::/32 2002::/16 3fff::/20].map { |range| IPAddr.new(range) }.freeze

  module_function

  def get_json(host, path, params: {}, token: nil)
    path = "#{path}?#{URI.encode_www_form(params)}" if params.any?
    request = Net::HTTP::Get.new(path)
    request['Authorization'] = "Bearer #{token}" if token
    perform(host, request)
  end

  def post_json(host, path, params)
    request = Net::HTTP::Post.new(path)
    request.set_form_data(params)
    perform(host, request)
  end

  def public_address?(address)
    ip = IPAddr.new(address)
    return BLOCKED.none? { |range| range.include?(ip) } if ip.ipv4?

    PUBLIC_IPV6.include?(ip) && BLOCKED_IPV6.none? { |range| range.include?(ip) }
  end

  def public_host?(host)
    resolve(host).present?
  rescue Error
    false
  end

  # @return [Hash] the parsed answer
  def perform(host, request)
    request['Accept'] = 'application/json'
    request['User-Agent'] = 'voctoweb'

    http = Net::HTTP.new(host, 443, nil)
    # connect to exactly the address that was checked
    http.ipaddr = resolve(host)
    http.use_ssl = true
    http.open_timeout = http.read_timeout = http.write_timeout = TIMEOUT

    body = +''
    Timeout.timeout(TIMEOUT * 3) do
      http.start do
        http.request(request) do |response|
          raise Error, "#{host} answered with #{response.code}" unless response.is_a?(Net::HTTPSuccess)

          response.read_body do |chunk|
            body << chunk
            raise Error, "answer of #{host} is too large" if body.bytesize > MAX_SIZE
          end
        end
      end
    end

    data = JSON.parse(body)
    data.is_a?(Hash) ? data : raise(Error, "unexpected answer of #{host}")
  rescue JSON::ParserError
    raise Error, "#{host} did not return JSON"
  rescue SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError, EOFError => e
    raise Error, "#{host}: #{e.message}"
  end

  def resolve(host)
    addresses = Resolv.getaddresses(host)
    raise Error, "#{host} not found" if addresses.empty?
    # do not pick the public one of several, nobody needs mixed addresses
    raise Error, "#{host} is not a public server" unless addresses.all? { |address| public_address?(address) }

    addresses.find { |address| IPAddr.new(address).ipv4? } || addresses.first
  end
end
