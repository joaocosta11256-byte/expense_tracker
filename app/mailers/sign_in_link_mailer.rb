class SignInLinkMailer < ApplicationMailer
  # Called even when the password was wrong (user is nil); not calling `mail` sends nothing
  def sign_in_link
    @user = params[:user]
    return unless @user

    @token = @user.generate_token_for(:email_sign_in)
    mail subject: "Your sign-in link", to: @user.email_address
  end
end
