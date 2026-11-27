class SignInLinksController < ApplicationController
  allow_unauthenticated_access
  # Declared first so requests with bad tokens are counted too
  rate_limit to: 10, within: 3.minutes, with: -> { redirect_to new_session_path, alert: "Try again later." }
  before_action :set_user_by_token

  # GET only shows a confirmation button, so mail scanners that open links can't use one up
  def show
  end

  def create
    if claim_link
      terminate_session if authenticated?
      start_new_session_for @user
      redirect_to root_path, notice: "Signed in."
    else
      redirect_to new_session_path, alert: "Sign-in link is invalid or has expired."
    end
  end

  private
    def set_user_by_token
      @user = User.find_by_token_for(:email_sign_in, params[:token])
      redirect_to new_session_path, alert: "Sign-in link is invalid or has expired." unless @user
    end

    # Only one of two simultaneous clicks on the same link wins
    def claim_link
      User.where(id: @user.id, last_signed_in_at: @user.last_signed_in_at)
        .update_all(last_signed_in_at: Time.current) == 1
    end
end
