# Copies the preview image, so visitors do not have to contact the video's host for it
class ExternalVideoPreviewWorker
  include Sidekiq::Worker

  def perform(external_video_id, image_url)
    video = ExternalVideo.find_by(id: external_video_id)
    return unless video

    # images come from the same, approved host as the video
    unless video.embeddable? && ExternalVideo.host_of(image_url) == video.host
      return logger.warn("not fetching preview from #{image_url}")
    end

    response = ExternalHttp.get(image_url, max_size: ExternalVideoPreview::MAX_SIZE)
    return logger.warn("no preview image at #{image_url}") unless response.success?

    # trust the image data, not what the server claims it to be
    content_type = Marcel::MimeType.for(StringIO.new(response.body))
    return logger.warn("unsupported image type #{content_type} at #{image_url}") unless content_type.in?(ExternalVideoPreview::CONTENT_TYPES)

    video.store_preview(response.body, content_type)
  end
end
