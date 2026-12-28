# frozen_string_literal: true

require 'net/http'

# HTTP client for hosts we do not run: https only, time and size limited, and
# redirects are followed only within the same host.
module ExternalHttp
  class Error < StandardError; end

  TIMEOUT = 10
  MAX_SIZE = 10 * 1024 * 1024
  MAX_REDIRECTS = 3

  Response = Struct.new(:code, :content_type, :body, keyword_init: true) do
    def success?
      code.between?(200, 299)
    end
  end

  module_function

  def get(url, max_size: MAX_SIZE)
    request(Net::HTTP::Get, url, max_size: max_size)
  end

  # A redirect to another host counts as an answer, mirrors work this way
  def head(url)
    request(Net::HTTP::Head, url, max_size: 0)
  end

  def get_json(url)
    response = get(url)
    raise Error, "#{url} answered with #{response.code}" unless response.success?

    JSON.parse(response.body)
  rescue JSON::ParserError
    raise Error, "#{url} did not return JSON"
  end

  def request(verb, url, max_size:, redirects: MAX_REDIRECTS)
    uri = URI.parse(url)
    raise Error, "#{url} is not an https URL" unless uri.is_a?(URI::HTTPS) && uri.host.present?

    result = perform(verb, uri, max_size)
    location = result.delete(:location)
    return Response.new(**result) unless location && redirects.positive?

    target = URI.join(uri, location)
    return Response.new(**result) unless target.scheme == 'https' && target.host == uri.host

    request(verb, target.to_s, max_size: max_size, redirects: redirects - 1)
  rescue URI::InvalidURIError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError, EOFError => e
    raise Error, "#{url}: #{e.message}"
  end

  def perform(verb, uri, max_size)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
      http.request(verb.new(uri, 'User-Agent' => 'voctoweb')) do |response|
        body = +''
        response.read_body do |chunk|
          body << chunk
          raise Error, "#{uri} is larger than #{max_size} bytes" if body.bytesize > max_size
        end
        location = response['location'] if response.is_a?(Net::HTTPRedirection)
        return { code: response.code.to_i, content_type: response.content_type, body: body, location: location }
      end
    end
  end
end
