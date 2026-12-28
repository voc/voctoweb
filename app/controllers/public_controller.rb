class PublicController < ActionController::Base
  include ApiErrorResponses
  respond_to :json

  def index
  end

  def oembed
    request.format = :json unless %w(json xml).include? request.format
    respond_to do |format|
      if parse_url_param
        format.json
        format.xml
      else
        format.json { render json: { status: :error } }
        format.xml { render xml: { status: :error } }
      end
    end
  end

  private

  def parse_url_param
    return unless params[:url]

    uri = URI.parse(params[:url])
    return unless allowed_url?(uri)

    @event = Event.find_by!(slug: slug_from_uri(uri))
    @conference = @event.conference
    max_width = params[:maxwidth] || @conference.aspect_ratio_width
    max_height = params[:maxheight] || @conference.aspect_ratio_height

    # external videos have no known size, an empty recording only applies the limits
    recording = @event.video_recordings.first
    recording ||= Recording.new if @event.playable_external_videos.any?
    fail ActiveRecord::RecordNotFound unless recording

    @width = recording.min_width(max_width)
    @height = recording.min_height(max_height)
    true
  rescue URI::InvalidURIError
    false
  end

  def allowed_url?(uri)
    return true unless Rails.env.production?
    return if uri.host != Settings.frontend_host
    return unless uri.path.starts_with?('/v/')

    true
  end

  def slug_from_uri(uri)
    uri.path[3..-1]
  end
end
