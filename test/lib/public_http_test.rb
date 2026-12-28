require 'test_helper'
require 'minitest/mock'

class PublicHttpTest < ActiveSupport::TestCase
  test 'only public addresses' do
    %w[127.0.0.1 10.1.2.3 172.31.0.1 192.168.1.1 169.254.169.254 100.64.0.1 0.0.0.0 224.0.0.1 255.255.255.255
       ::1 :: fe80::1 fc00::1 ::ffff:127.0.0.1 64:ff9b::7f00:1 2002:7f00:1:: 2001:db8::1 ff02::1].each do |address|
      refute PublicHttp.public_address?(address), address
    end
    %w[5.9.119.202 1.1.1.1 2a01:4f8::1 2606:4700::1111].each { |address| assert PublicHttp.public_address?(address), address }
  end

  test 'refuses servers with any internal address before connecting' do
    [[], %w[127.0.0.1], %w[1.1.1.1 10.0.0.1]].each do |addresses|
      Resolv.stub(:getaddresses, addresses) do
        Net::HTTP.stub(:new, ->(*) { FakeHttp.new }) do
          assert_raises(PublicHttp::Error) { PublicHttp.get_json('evil.example', '/') }
        end
        refute PublicHttp.public_host?('evil.example')
      end
    end
  end

  # fails the test if it is used
  class FakeHttp
    def method_missing(name, *) = raise("connected: #{name}")
    def respond_to_missing?(*) = true
    def ipaddr=(_address); end
  end
end
