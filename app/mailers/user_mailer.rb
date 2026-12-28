class UserMailer < ActionMailer::Base
  default from: -> { ENV.fetch('DEVISE_FROM', "noreply@#{Settings.frontend_host}") }

  def login_link(email, token)
    @token = token
    mail to: email, subject: "Your login link for #{Settings.frontend_host}"
  end
end
