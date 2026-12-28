module Frontend
  class AccountsController < AccountController
    def show
      @accesses = current_user.person_accesses.includes(person: :events).sort_by { |access| access.person.name }
      @claimable = current_user.claimable_people
      @query = params[:q].to_s.strip
      return if @query.length < 3

      @results = Person.where('name ILIKE :q OR public_name ILIKE :q', q: "%#{Person.sanitize_sql_like(@query)}%")
                       .where.not(id: current_user.person_accesses.select(:person_id))
                       .includes(:events).order(:name).limit(20)
    end

    def logout
      session.delete(:user_id)
      redirect_to login_path, notice: 'Logged out'
    end

    def destroy
      current_user.destroy!
      session.delete(:user_id)
      redirect_to login_path, notice: 'Your account has been deleted. Your talks and speaker profiles are still there.'
    end

    def remove_identity
      if current_user.identities.count > 1
        current_user.identities.find(params[:id]).destroy!
        redirect_to account_path, notice: 'Login removed'
      else
        redirect_to account_path, alert: 'You need at least one way to log in'
      end
    end
  end
end
