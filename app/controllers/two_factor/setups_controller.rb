class TwoFactor::SetupsController < ApplicationController
  include PendingTwoFactor

  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }
  before_action :require_pending_two_factor_user
  before_action :require_two_factor_not_enabled

  def new
    response.headers["Cache-Control"] = "no-store"
    # Kept in the encrypted session until a code proves the app has it; only then is it saved
    session[:pending_two_factor]["otp_secret"] ||= User.generate_otp_secret
    @secret = session[:pending_two_factor]["otp_secret"]
    @qr_code = RQRCode::QRCode.new(pending_two_factor_user.otp_provisioning_uri(@secret))
  end

  def create
    secret = session.dig(:pending_two_factor, "otp_secret")

    if secret && (codes = pending_two_factor_user.enable_two_factor!(secret, params[:code]))
      complete_two_factor_sign_in
      session[:new_recovery_codes] = codes
      redirect_to recovery_codes_path, notice: "Two-factor authentication is on."
    elsif record_failed_code_attempt
      redirect_to new_session_path, alert: "Too many wrong codes. Please sign in again."
    else
      redirect_to new_two_factor_setup_path, alert: "That code didn't match. Check that your phone's clock is right and try again."
    end
  end

  private
    # Setup can never replace an authenticator that is already configured
    def require_two_factor_not_enabled
      redirect_to new_two_factor_challenge_path if pending_two_factor_user.two_factor_enabled?
    end
end
