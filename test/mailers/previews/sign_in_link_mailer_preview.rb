# Preview this email at http://localhost:3000/rails/mailers/sign_in_link_mailer/sign_in_link
class SignInLinkMailerPreview < ActionMailer::Preview
  def sign_in_link
    SignInLinkMailer.with(user: User.take).sign_in_link
  end
end
