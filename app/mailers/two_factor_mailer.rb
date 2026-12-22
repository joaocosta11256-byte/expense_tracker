class TwoFactorMailer < ApplicationMailer
  def authenticator_replaced
    @replaced_at = params[:replaced_at]
    mail subject: "Your authenticator app was replaced", to: params[:user].email_address
  end
end
