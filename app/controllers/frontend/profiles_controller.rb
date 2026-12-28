module Frontend
  # Speaker profiles (people) as seen by the users managing them
  class ProfilesController < AccountController
    before_action :load_person, except: :claim

    # Granted at once if we know the user's account or address from a trusted
    # source, otherwise an admin decides
    def claim
      person = Person.find(params[:id])
      access = current_user.person_accesses.find_or_initialize_by(person: person)
      return redirect_to account_path if access.persisted? && !access.pending?

      if current_user.claimable_people.include?(person)
        access.grant!('identity')
        redirect_to edit_profile_path(person.id), notice: "You can manage #{person.name} now"
      else
        access.update!(message: params[:message].to_s.strip.first(1000))
        redirect_to account_path, notice: 'Thanks, we will check your request'
      end
    end

    def edit
      @others = current_user.people.where.not(id: @person.id).order(:name)
    end

    def update
      if @person.update(profile_params)
        redirect_to edit_profile_path(@person.id), notice: 'Saved'
      else
        @others = current_user.people.where.not(id: @person.id).order(:name)
        flash.now[:alert] = @person.errors.full_messages.to_sentence
        render :edit, status: :unprocessable_entity
      end
    end

    def import
      raise ProfileImport::Error, 'Please choose a file' unless params[:file].respond_to?(:read)

      ProfileImport.new(params[:file].read(ProfileImport::MAX_SIZE + 1).to_s.force_encoding('UTF-8')).apply(@person)
      redirect_to edit_profile_path(@person.id), notice: 'Profile imported'
    rescue ProfileImport::Error => e
      redirect_to edit_profile_path(@person.id), alert: e.message
    end

    # Both have to be managed by the user, so nobody can take over somebody else's talks
    def merge
      other = current_user.people.find(params[:other_id])
      other.merge_into!(@person)
      redirect_to edit_profile_path(@person.id), notice: "#{other.name} was merged into this profile"
    rescue ArgumentError
      redirect_to edit_profile_path(@person.id), alert: 'Please choose another profile'
    end

    private

    # not to_param, which is the identifier of the schedule
    def load_person
      @person = current_user.people.find(params[:id])
    end

    # The name comes from the schedule. link ids of other people are rejected by Rails.
    def profile_params
      params.require(:person).permit(:public_name, :description, links_attributes: %i[id url name link_type _destroy])
    end
  end
end
