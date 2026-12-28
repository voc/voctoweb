module Frontend
  class ExternalVideoPreviewsController < FrontendController
    def show
      preview = ExternalVideoPreview.find_by!(external_video_id: params[:id])

      # the URL contains a digest of the image
      expires_in 1.year, public: true
      response.headers['X-Content-Type-Options'] = 'nosniff'
      send_data preview.data, type: preview.content_type, disposition: 'inline'
    end
  end
end
