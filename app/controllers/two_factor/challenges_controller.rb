class TwoFactor::ChallengesController < ApplicationController
  include PendingTwoFactor

  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }
  # Per account as well: six digits are guessable without a cap across sessions and IPs
  rate_limit to: 10, within: 15.minutes, only: :create, name: "per-account", by: -> { pending_two_factor_rate_limit_key },
    with: -> { redirect_to new_session_path, alert: "Try again later." }
  # The 5-attempt limit in the session is only for usability (a replayed cookie resets it);
  # these per-account limits are what actually caps guessing
  rate_limit to: 50, within: 1.day, only: :create, name: "per-account-daily", by: -> { pending_two_factor_rate_limit_key },
    with: -> { redirect_to new_session_path, alert: "Try again later." }
  before_action :require_pending_two_factor_user
  before_action :require_two_factor_enabled

  def new
  end

  def create
    if pending_two_factor_user.verify_otp(params[:code])
      complete_two_factor_sign_in
      redirect_to after_authentication_url
    elsif pending_two_factor_user.consume_recovery_code(params[:code])
      complete_two_factor_sign_in
      flash[:recovery_codes_left] = Current.user.recovery_codes.where(used_at: nil).count
      redirect_to after_authentication_url
    elsif record_failed_code_attempt
      redirect_to new_session_path, alert: "Too many wrong codes. Please sign in again."
    else
      redirect_to new_two_factor_challenge_path, alert: "That code didn't work. Try the current one from your app."
    end
  end

  private
    def require_two_factor_enabled
      redirect_to new_two_factor_setup_path unless pending_two_factor_user.two_factor_enabled?
    end
end
