class Api::OrganisationsController < ApiController
  protect_from_forgery except: %i(create)
  before_action :set_organisation, only: [:show, :update, :destroy]

  # GET /api/organisations.json
  # GET /api/organisations.json?wikidata_id=Q123
  # GET /api/organisations.json?slug=ccc
  # GET /api/organisations.json?name=Chaos%20Computer%20Club
  def index
    @organisations = Organisation.order(:name)
    @organisations = @organisations.where(slug: params[:slug]) if params[:slug].present?
    @organisations = @organisations.where(wikidata_id: params[:wikidata_id]) if params[:wikidata_id].present?
    @organisations = @organisations.where(name: params[:name]) if params[:name].present?
  end

  # GET /api/organisations/1.json
  def show
  end

  # POST /api/organisations.json
  def create
    @organisation = Organisation.new(organisation_params)

    respond_to do |format|
      if @organisation.save
        format.json { render :show, status: :created }
      else
        format.json { render json: @organisation.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /api/organisations/1.json
  def update
    respond_to do |format|
      if @organisation.update(organisation_params)
        format.json { render :show, status: :ok }
      else
        format.json { render json: @organisation.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /api/organisations/1.json
  def destroy
    @organisation.destroy
    respond_to do |format|
      format.json { head :no_content }
    end
  end

  private

  def set_organisation
    @organisation = Organisation.find(params[:id])
  end

  def organisation_params
    permitted = params.require(:organisation).permit(:name, :slug, :url, :description, :inception_date, :wikidata_id, metadata: {})
    # permit drops an explicit null for metadata, treat it as "clear"
    permitted[:metadata] = {} if params[:organisation].key?(:metadata) && params[:organisation][:metadata].nil?
    permitted
  end
end
