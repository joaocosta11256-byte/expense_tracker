# Preview this email at http://localhost:3000/rails/mailers/two_factor_mailer/authenticator_replaced
class TwoFactorMailerPreview < ActionMailer::Preview
  def authenticator_replaced
    TwoFactorMailer.with(user: User.take, replaced_at: Time.current).authenticator_replaced
  end
end
