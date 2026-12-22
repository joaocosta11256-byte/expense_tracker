# Time-based one-time passwords (RFC 6238) for the mandatory second factor, plus single-use
# recovery codes for when the authenticator app is lost.
module User::TwoFactor
  extend ActiveSupport::Concern

  OTP_ISSUER = "Expense Tracker".freeze
  RECOVERY_CODE_COUNT = 10
  # Accept the previous 30-second step too, so a code typed just as it rolls over still works
  OTP_DRIFT = 30

  included do
    encrypts :otp_secret
    has_many :recovery_codes, dependent: :delete_all
  end

  class_methods do
    def generate_otp_secret
      ROTP::Base32.random
    end
  end

  def two_factor_enabled?
    otp_secret.present?
  end

  def otp_provisioning_uri(secret = otp_secret)
    ROTP::TOTP.new(secret, issuer: OTP_ISSUER).provisioning_uri(email_address)
  end

  # Turns 2FA on only when the code proves the authenticator has the secret.
  # Returns the new recovery codes (shown once), or nil when the code is wrong.
  def enable_two_factor!(secret, code)
    timestamp = matching_otp_timestamp(secret, code)
    return unless timestamp

    checked = credentials_stamp
    # Locked and re-checked so two setups racing for one account can't overwrite each other,
    # and a password reset in the meantime stops this one
    with_lock do
      next if two_factor_enabled? || credentials_stamp != checked

      update!(otp_secret: secret, otp_last_used_at: timestamp)
      regenerate_recovery_codes!
    end
  end

  # Swaps the authenticator once a code proves the new one has the secret, and signs out every session.
  # `replacing` is the credentials stamp from when the user confirmed it was them. Returns the new recovery codes, or nil.
  def replace_two_factor!(secret, code, replacing:)
    timestamp = matching_otp_timestamp(secret, code)
    return unless timestamp

    # Compared under the lock, so of two replacements racing only the first one counts
    with_lock do
      next unless two_factor_enabled? && credentials_stamp == replacing

      update!(otp_secret: secret, otp_last_used_at: timestamp)
      sessions.destroy_all
      regenerate_recovery_codes!
    end
  end

  def verify_otp(code)
    code = normalize_otp(code)
    return false unless two_factor_enabled? && code

    timestamp = ROTP::TOTP.new(otp_secret).verify(code, drift_behind: OTP_DRIFT, after: otp_last_used_at)
    # Conditional update so two requests racing with the same code can't both win
    timestamp.present? && User.where(id: id).where("otp_last_used_at IS NULL OR otp_last_used_at < ?", timestamp)
      .update_all(otp_last_used_at: timestamp) == 1
  end

  # Returns the new recovery codes, or nil when the code is wrong.
  def renew_recovery_codes!(code)
    checked = credentials_stamp
    return unless verify_otp(code)

    # A replacement that finished in the meantime made its own codes, which a code from the old app mustn't undo
    with_lock { regenerate_recovery_codes! if credentials_stamp == checked }
  end

  def regenerate_recovery_codes!
    codes = Array.new(RECOVERY_CODE_COUNT) { SecureRandom.alphanumeric(10).downcase.scan(/.{5}/).join("-") }
    transaction do
      recovery_codes.delete_all
      codes.each { |code| recovery_codes.create!(code_digest: RecoveryCode.digest(code)) }
    end
    codes
  end

  def consume_recovery_code(code)
    return false unless code.is_a?(String)

    recovery_codes.where(code_digest: RecoveryCode.digest(code), used_at: nil).update_all(used_at: Time.current) == 1
  end

  private
    # No replay check: it is for a secret that isn't in use yet
    def matching_otp_timestamp(secret, code)
      code = normalize_otp(code)
      ROTP::TOTP.new(secret).verify(code, drift_behind: OTP_DRIFT) if code
    end

    def normalize_otp(code)
      digits = code.is_a?(String) ? code.delete(" ") : ""
      digits if digits.match?(/\A\d{6}\z/)
    end
end
