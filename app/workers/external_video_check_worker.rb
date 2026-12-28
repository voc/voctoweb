# Checks whether external videos still exist. Videos which are gone are hidden,
# so the next copy of the talk (if there is one) takes over.
class ExternalVideoCheckWorker
  include Sidekiq::Worker

  GONE = [401, 403, 404, 410].freeze
  PEERTUBE_PUBLIC = 1
  PEERTUBE_UNLISTED = 2

  def self.enqueue_all
    ExternalVideo.find_each { |video| perform_async(video.id) }
  end

  def perform(external_video_id)
    video = ExternalVideo.find_by(id: external_video_id)
    return unless video

    gone = gone?(video)
    failed_checks = gone ? video.failed_checks + 1 : 0
    logger.warn("#{video.url} is gone (check #{failed_checks})") if gone

    if failed_checks == video.failed_checks
      video.update_column(:checked_at, Time.current)
    else
      video.update!(failed_checks: failed_checks, checked_at: Time.current)
    end
  rescue ExternalHttp::Error => e
    # the host being down says nothing about the video, keep the last result
    logger.warn("could not check #{video.url}: #{e.message}")
  end

  private

  def gone?(video)
    return GONE.include?(ExternalHttp.head(video.url).code) unless video.peertube?

    response = ExternalHttp.get("https://#{video.host}/api/v1/videos/#{video.embed_url.split('/').last}")
    return true if GONE.include?(response.code)
    raise ExternalHttp::Error, "answered with #{response.code}" unless response.success?

    privacy = JSON.parse(response.body).dig('privacy', 'id')
    ![PEERTUBE_PUBLIC, PEERTUBE_UNLISTED].include?(privacy)
  rescue JSON::ParserError
    raise ExternalHttp::Error, 'did not return JSON'
  end
end
