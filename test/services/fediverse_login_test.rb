require 'test_helper'
require 'minitest/mock'

class FediverseLoginTest < ActiveSupport::TestCase
  test 'accounts from profile urls' do
    { 'https://Chaos.social/@Alice' => 'alice@chaos.social', 'https://a.example/users/bob/' => 'bob@a.example' }
      .each { |url, account| assert_equal account, FediverseAccount.from_url(url) }
    ['https://a.example/@alice@b.example', 'https://a.example/@alice/123', 'https://a.example/', 'nope', nil, 'http://[']
      .each { |url| assert_nil FediverseAccount.from_url(url), url.inspect }
  end

  test 'parses handles' do
    { '@Alice@chaos.social ' => %w[alice chaos.social], 'alice@chaos.social' => %w[alice chaos.social],
      'https://chaos.social/@alice' => %w[alice chaos.social], 'chaos.social' => [nil, 'chaos.social'] }
      .each { |input, parsed| assert_equal parsed, FediverseAccount.parse(input) }
    ['', '@alice', 'localhost', '127.0.0.1', '@a@localhost', 'a@b.example:8080', 'a@b.example/x', "a@b.example\nx"]
      .each { |input| assert_nil FediverseAccount.parse(input), input.inspect }
  end
end
