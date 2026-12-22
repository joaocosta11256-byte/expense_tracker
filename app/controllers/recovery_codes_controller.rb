class RecoveryCodesController < ApplicationController
  include NewRecoveryCodes

  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to recovery_codes_path, alert: "Try again later." }
  # A stolen session spread over many IPs mustn't be able to guess its way to new codes
  rate_limit to: 10, within: 15.minutes, only: :create, name: "per-account", by: -> { Current.user.id },
    with: -> { redirect_to recovery_codes_path, alert: "Try again later." }
  rate_limit to: 50, within: 1.day, only: :create, name: "per-account-daily", by: -> { Current.user.id },
    with: -> { redirect_to recovery_codes_path, alert: "Try again later." }

  def show
    response.headers["Cache-Control"] = "no-store"
    # Freshly generated codes are shown exactly once
    @new_codes = take_new_recovery_codes
    @remaining = Current.user.recovery_codes.where(used_at: nil).count
  end

  def create
    if codes = Current.user.renew_recovery_codes!(params[:code])
      keep_new_recovery_codes codes
      redirect_to recovery_codes_path, notice: "New recovery codes generated. The old ones no longer work."
    else
      redirect_to recovery_codes_path, alert: "That code didn't work. Try the current one from your app."
    end
  end
end
