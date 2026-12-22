# Moves a signed-in user to a new authenticator app. The old one keeps working until a code
# from the new one is accepted.
class TwoFactor::ReplacementsController < ApplicationController
  include NewRecoveryCodes

  PENDING_TIMEOUT = 10.minutes

  rate_limit to: 10, within: 3.minutes, only: %i[ create update ], with: -> { too_many_attempts }
  # Per account as well, so a stolen session can't be used to guess the password or a code from many IPs
  rate_limit to: 10, within: 15.minutes, only: %i[ create update ], name: "per-account", by: -> { Current.user.id },
    with: -> { too_many_attempts }
  rate_limit to: 50, within: 1.day, only: %i[ create update ], name: "per-account-daily", by: -> { Current.user.id },
    with: -> { too_many_attempts }
  before_action :require_pending_replacement, only: %i[ edit update ]

  def new
  end

  def create
    password, code = params.expect(:password, :code)

    if confirm_identity(password, code)
      renew_session
      session[:pending_replacement] = {
        "session_id" => Current.session.id, "started_at" => Time.current.to_i,
        "otp_secret" => User.generate_otp_secret, "replacing" => Current.user.credentials_stamp
      }
      redirect_to edit_two_factor_replacement_path
    else
      redirect_to new_two_factor_replacement_path, alert: "That password or code didn't work. Each code can only be used once."
    end
  end

  def edit
    response.headers["Cache-Control"] = "no-store"
    @secret = pending_replacement["otp_secret"]
  end

  def update
    user = Current.user
    codes = user.replace_two_factor!(pending_replacement["otp_secret"], params[:code], replacing: pending_replacement["replacing"])

    if codes
      # First, because the owner must hear about it even if the session can't be renewed
      TwoFactorMailer.with(user: user, replaced_at: Time.current).authenticator_replaced.deliver_later
      session.delete(:pending_replacement)
      start_new_session_for user
      keep_new_recovery_codes codes
      redirect_to recovery_codes_path, notice: "Your new authenticator app is on. The old one no longer works."
    else
      redirect_to edit_two_factor_replacement_path, alert: "That code didn't match. Check that your phone's clock is right and try again."
    end
  end

  private
    # The password goes first, so getting it wrong doesn't use up a recovery code
    def confirm_identity(password, code)
      Current.user.authenticate(password) && (Current.user.verify_otp(code) || Current.user.consume_recovery_code(code))
    end

    # Whoever holds a copy of the old cookie must not see the new key
    def renew_session
      user = Current.user
      terminate_session
      start_new_session_for user
    end

    # Cookies can be replayed, so it only counts in the session that started it and
    # while the password and the authenticator it replaces are still the current ones
    def pending_replacement
      pending = session[:pending_replacement]
      return unless pending && pending["session_id"] == Current.session.id

      pending if pending["started_at"] > PENDING_TIMEOUT.ago.to_i && pending["replacing"] == Current.user.credentials_stamp
    end

    def require_pending_replacement
      return if pending_replacement

      session.delete(:pending_replacement)
      redirect_to new_two_factor_replacement_path, alert: "Please confirm it's you again."
    end

    def too_many_attempts
      redirect_to recovery_codes_path, alert: "Try again later."
    end
end
