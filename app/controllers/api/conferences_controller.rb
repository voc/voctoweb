class Api::ConferencesController < ApiController
  protect_from_forgery except: %i(create)
  before_action :set_conference, only: [:show, :edit, :update, :destroy]

  # GET /api/conferences.json
  # GET /api/conferences.json?acronym=39c3
  def index
    @conferences = Conference.includes(:organizers, :parent)
    @conferences = @conferences.where(acronym: params[:acronym]) if params[:acronym].present?
  end

  # GET /api/conferences/1.json
  # GET /api/conferences/39c3.json
  def show
  end

  # GET /api/conferences/new
  def new
    @conference = Conference.new
  end

  # GET /api/conferences/1/edit
  def edit
  end

  # POST /api/conferences.json
  def create
    @conference = Conference.new(conference_params)

    respond_to do |format|
      if @conference.save
        @conference.url_changed! if @conference.schedule_url.present?
        format.json { render :show, status: :created }
      else
        Rails.logger.info("JSON: failed to create conference: #{@conference.errors.inspect}")
        format.json { render json: @conference.errors.messages, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /api/conferences/1.json
  def update
    fail ActiveRecord::RecordNotFound unless @conference

    respond_to do |format|
      if @conference.update(conference_params)
        format.json { render :show, status: :ok }
      else
        format.json { render json: @conference.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /api/conferences/1.json
  def destroy
    @conference.destroy
    respond_to do |format|
      format.json { head :no_content }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  # Numeric ids look up by id, anything else by acronym (same as the public API).
  def set_conference
    @conference = if params[:id] =~ /\A[0-9]+\z/
                    Conference.find(params[:id])
                  else
                    Conference.find_by!(acronym: params[:id])
                  end
  end

  ARRAY_PARAMS = %i[languages organizer_ids organizer_slugs].freeze

  def conference_params
    permitted = params.require(:conference).permit(:acronym, :schedule_url, :recordings_path, :images_path, :metadata, :slug, :aspect_ratio, :logo, :title,
                                                   :conference_type, :starts_at, :ends_at, :parent_id, :parent_acronym,
                                                   languages: [], organizer_ids: [], organizer_slugs: [])
    # permit drops explicit nulls for array params, treat them as "clear"
    ARRAY_PARAMS.each do |key|
      permitted[key] = [] if params[:conference].key?(key) && params[:conference][key].nil?
    end
    permitted
  end
end
