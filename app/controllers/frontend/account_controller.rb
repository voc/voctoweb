module Frontend
  # Base for everything that needs, or creates, a logged in user
  class AccountController < FrontendController
    protect_from_forgery with: :exception

    before_action :no_store
    before_action :require_user

    helper_method :current_user

    private

    def current_user
      @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
    end

    def require_user
      redirect_to login_path, alert: 'Please log in first' unless current_user
    end

    def no_store
      response.headers['Cache-Control'] = 'no-store'
      response.headers['Referrer-Policy'] = 'same-origin'
      response.headers['X-Frame-Options'] = 'DENY'
    end
  end
end
