class SessionsController < ApplicationController
  # After this many failed sign ins for one account (from any IP), a correct password no longer
  # signs in directly: the owner gets a one-time link by email instead of being locked out.
  FAILED_ATTEMPTS_LIMIT = 10
  FAILED_ATTEMPTS_WINDOW = 15.minutes

  allow_unauthenticated_access only: %i[ new create ]
  before_action :redirect_signed_in_user, only: :new
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Try again later." }

  def new
  end

  def create
    # expect rejects arrays/hashes, which would otherwise dodge the per-account counter
    email_address, password = params.expect(:email_address, :password)
    user = User.authenticate_by(email_address: email_address, password: password)

    if email_confirmation_required?
      # Same answer (and the same queued job) whether the password was right or not,
      # so guessing teaches an attacker nothing; the mailer drops the message without a user
      SignInLinkMailer.with(user: user).sign_in_link.deliver_later
      redirect_to new_session_path, notice: "For your security, we've emailed a sign-in link to this account's address if the password was correct."
    elsif user
      start_new_session_for user
      redirect_to after_authentication_url
    else
      record_failed_attempt
      redirect_to new_session_path, alert: "Try another email address or password."
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end

  private
    def failed_attempts_key
      "sign-in-failures:#{normalized_email_param}"
    end

    def email_confirmation_required?
      Rails.cache.read(failed_attempts_key, raw: true).to_i >= FAILED_ATTEMPTS_LIMIT
    end

    def record_failed_attempt
      Rails.cache.increment(failed_attempts_key, 1, expires_in: FAILED_ATTEMPTS_WINDOW)
    end
end
