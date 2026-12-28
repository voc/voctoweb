require 'test_helper'
require 'minitest/mock'

class LinkEnricherTest < ActiveSupport::TestCase
  test 'does not fetch pages of internal servers' do
    Resolv.stub(:getaddresses, ['127.0.0.1']) do
      assert_nil LinkEnricher.enrich_from_opengraph('http://internal.example/').name
      assert_nil LinkEnricher.enrich_via_webfinger('https://internal.example/@alice')
    end
  end

  test 'detects fediverse servers' do
    { '/users/alice' => 'MASTODON', '/accounts/alice' => 'PEERTUBE' }.each do |path, service|
      answer = { 'links' => [{ 'rel' => 'self', 'type' => 'application/activity+json', 'href' => "https://a.example#{path}" }] }
      PublicHttp.stub(:get_json, answer) do
        result = LinkEnricher.enrich_via_webfinger("https://a.example#{path}")
        assert_equal [service, 'ACTIVITYPUB'], [result.service, result.link_type]
      end
    end
    PublicHttp.stub(:get_json, ->(*) { raise PublicHttp::Error }) { assert_nil LinkEnricher.enrich_via_webfinger('https://a.example/@alice') }
  end
end
