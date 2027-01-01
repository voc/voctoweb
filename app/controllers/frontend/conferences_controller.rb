module Frontend
  class ConferencesController < FrontendController
    SORT_PARAM = {
      'name' => 'title',
      'duration' => 'duration',
      'date' => 'date desc, release_date desc',
      'view_count' => 'view_count desc'
    }.freeze

    # how an event has to be available in the chosen language, first is default
    LANGUAGE_SCOPES = {
      'audio' => :spoken_in,
      'original' => :originally_in,
      'translation' => :translated_into,
      'any' => :spoken_or_subtitled_in
    }.freeze

    before_action :check_sort_param, only: %w(show)

    def all
      @conferences = conferences_with_events.order('event_last_released_at DESC')
      respond_to do |format|
        format.html { render :list }
      end
    end

    def browse
      return show if slug_matches_conference

      @folders = conferences_folder_tree_at(params[:slug] || '')
      return redirect_to root_url if @folders.blank?

      respond_to do |format|
        format.html { render :browse }
      end
    end

    def show
      @conference = Conference.find_by!(acronym: params[:acronym]) unless @conference
      events = @conference.events
      if params[:tag]
        @tag = params[:tag]
        events = events.where('? = ANY (events.tags)', @tag)
      end

      @languages = events.available_languages & Languages.selectable
      @events = filter_by_language(events).includes(:conference).reorder(sort_param)

      respond_to do |format|
        format.html { render :show }
      end
    end

    private

    def slug_matches_conference
      @conference = Conference.find_by(slug: params[:slug])
    end

    def conferences_folder_tree_at(path)
      tree = FolderTree.new
      tree.build(conferences_with_events.pluck(:id, :slug))
      folders = tree.folders_at(path)
      fail ActiveRecord::RecordNotFound unless folders

      tree.sort_folders(folders)
    end

    # Note: this filters on recorded events (with a recording), distinct from
    # Conference.with_events, which filters on released events
    # (event_last_released_at) which may not have any associated recordings.
    def conferences_with_events
      Conference.with_recorded_events
    end

    def filter_by_language(events)
      @via = LANGUAGE_SCOPES.key?(params[:via]) ? params[:via] : LANGUAGE_SCOPES.keys.first
      return events unless Languages.selectable.include?(params[:lang])

      @language = params[:lang]
      events.public_send(LANGUAGE_SCOPES[@via], @language)
    end

    def sort_param
      return SORT_PARAM[@sorting] if @sorting

      'view_count desc'
    end

    def check_sort_param
      return unless params[:sort]
      return unless SORT_PARAM.keys.include?(params[:sort])

      @sorting = params[:sort]
    end
  end
end
