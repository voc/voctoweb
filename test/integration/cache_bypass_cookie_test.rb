require 'test_helper'

class CacheBypassCookieTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  NAME = 'media_cache_bypass'.freeze

  setup do
    @previous_secret = ENV['CACHE_BYPASS_SECRET']
    ENV['CACHE_BYPASS_SECRET'] = 'testsecret'
  end

  teardown do
    ENV['CACHE_BYPASS_SECRET'] = @previous_secret
  end

  test 'value matches what nginx secure_link_md5 calculates' do
    # printf '1800000000 testsecret' | openssl md5 -binary | openssl base64 | tr '+/' '-_' | tr -d '='
    assert_equal 'Jakquwcj8we-iAByY_x55A.1800000000', CacheBypassCookie.value(Time.at(1_800_000_000))
  end

  test 'admins get a signed cookie without escaped characters' do
    sign_in create(:admin_user)
    get admin_api_keys_url

    assert_response :success
    assert_match(/\A[A-Za-z0-9_-]{22}\.[0-9]+\z/, raw_cookie)
    expires = Time.at(raw_cookie.split('.').last.to_i)
    assert_equal CacheBypassCookie.value(expires), raw_cookie
    assert_in_delta 12.hours.from_now, expires, 60
  end

  test 'anonymous visitors get no cookie' do
    get new_admin_user_session_url

    assert_response :success
    assert_nil raw_cookie
  end

  test 'logout removes the cookie' do
    sign_in create(:admin_user)
    get admin_api_keys_url
    assert cookies[NAME].present?

    delete destroy_admin_user_session_url
    assert cookies[NAME].blank?
  end

  test 'disabled without secret' do
    ENV['CACHE_BYPASS_SECRET'] = nil
    sign_in create(:admin_user)
    get admin_api_keys_url

    assert_response :success
    assert_nil raw_cookie
  end

  private

  # as sent in the header, nginx sees the value without any decoding
  def raw_cookie
    Array(response.headers['Set-Cookie']).join("\n")[/^#{NAME}=([^;]*)/, 1]
  end
end
