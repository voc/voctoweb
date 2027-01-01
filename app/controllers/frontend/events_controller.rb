module Frontend
  class EventsController < FrontendController
    before_action :load_event

    def show
      respond_to { |format| format.html }
    end

    def playlist_related
      @playlist = Playlist.related(@event)
      respond_to { |format| format.html { render :playlist } }
    end

    def playlist_conference
      @playlist = Playlist.for_conference(@conference, lead_event: @event)
      respond_to { |format| format.html { render :playlist } }
    end

    def audio_playlist_conference
      @playlist = Playlist.for_conference(@conference, lead_event: @event, audio: true)
      respond_to { |format| format.html { render :playlist } }
    end

    def postroll
      # Small conferences start over and may include the talk itself
      @events = related_events(3) - [@event]
      respond_to do |format|
        format.html { render layout: false }
        format.json { render json: @events.map { |event| postroll_json(event) } }
      end
    end

    # videoplayer suitable for embedding in an iframe
    def oembed
      @width = params[:width] || @event.conference.aspect_ratio_width
      @height = params[:height] || @event.conference.aspect_ratio_height
      response.headers.delete 'X-Frame-Options'
      render layout: 'frontend/oembed'
    end

    private

    def related_events(n)
      return Event.find(@event.related_event_ids(n)) if @event.metadata.is_a?(Hash) and @event.metadata['related'].present?

      @event.next_from_conference(n)
    end

    def postroll_json(event)
      {
        title: event.title,
        url: event_path(slug: event.slug),
        thumb: event.thumb_url,
        persons: event.persons,
        duration: event.duration
      }
    end

    def load_event
      @event = Event.find_by!("slug = ? OR guid = ?", params[:slug], params[:slug])

      if params[:slug] != @event.slug
        redirect_to event_url(slug: @event.slug)
      end

      @conference = @event.conference
      @player = ''
      if params[:player] && /\A[a-z]+\Z/.match(params[:player])
        @player = '_' + params[:player]
      end
    end
  end
end
