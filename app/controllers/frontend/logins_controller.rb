module Frontend
  # Login with a Fediverse account or a link sent by mail. Logged in users add
  # another identity to their account this way.
  class LoginsController < AccountController
    skip_before_action :require_user

    rate_limit to: 20, within: 10.minutes, only: %i[fediverse email confirm_email], with: :too_many_requests

    def new
    end

    def fediverse
      url, flow = fediverse_login.start(params[:handle])
      session[:fediverse_login] = flow.to_h
      redirect_to url, allow_other_host: true
    rescue FediverseLogin::Error => e
      redirect_to login_path, alert: e.message
    end

    def fediverse_callback
      stored = session.delete(:fediverse_login)
      flow = FediverseLogin::Flow.new(**stored.symbolize_keys) if stored
      unless flow && ActiveSupport::SecurityUtils.secure_compare(flow.state, params[:state].to_s)
        return redirect_to login_path, alert: 'This login has expired, please try again'
      end
      return redirect_to login_path, alert: "The login was cancelled on #{flow.host}" if params[:code].blank?

      account, name = fediverse_login.finish(flow, params[:code].to_s)
      login provider: 'fediverse', uid: account, name: name
    rescue FediverseLogin::Error => e
      redirect_to login_path, alert: e.message
    end

    def email
      token = LoginToken.issue(params[:email].to_s)
      UserMailer.login_link(LoginToken.normalize_value_for(:email, params[:email]), token).deliver_now if token
      # same answer in any case, it must not tell who has an account
      redirect_to login_path, notice: 'Check your mails, we have sent you a link to log in. It is valid for 30 minutes.'
    rescue ActiveRecord::RecordInvalid
      redirect_to login_path, alert: 'This is not a valid email address'
    end

    # Only asks for a click: mail filters open links, and would use up the token
    def confirm
      @token = params[:token].to_s
      @email = LoginToken.lookup(@token)&.email
      redirect_to login_path, alert: 'This link has expired or was already used' unless @email
    end

    def confirm_email
      email = LoginToken.redeem(params[:token])
      return redirect_to login_path, alert: 'This link has expired or was already used' unless email

      login provider: 'email', uid: email
    end

    private

    def fediverse_login
      FediverseLogin.new(login_fediverse_callback_url)
    end

    def login(**identity)
      user = User.login(**identity, current_user: current_user)
      session[:user_id] = user.id
      redirect_to account_path, notice: "Logged in with #{identity[:uid]}"
    rescue User::IdentityTaken
      redirect_to account_path, alert: "#{identity[:uid]} already belongs to another account. Log out and use it to log in there."
    end

    def too_many_requests
      redirect_to login_path, alert: 'Too many attempts, please wait a few minutes'
    end
  end
end
