class User < ApplicationRecord
  include PasswordPolicy
  include TwoFactor

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :categories, dependent: :destroy
  has_many :entries, through: :categories
  has_many :recurring_entries, through: :categories
  has_many :savings_goals, dependent: :destroy
  has_many :categorization_rules, dependent: :destroy
  has_many :imports, dependent: :destroy

  SIGN_IN_LINK_EXPIRY = 15.minutes

  # Tied to the last sign in (which only moves forward, so using the link uses it up)
  # and to the password, so a reset kills any link already sent
  generates_token_for :email_sign_in, expires_in: SIGN_IN_LINK_EXPIRY do
    [ last_signed_in_at&.to_f, password_salt.last(10) ]
  end

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  # Changes with the password and with the authenticator, so whatever was started before either changed can be refused
  def credentials_stamp
    Digest::SHA256.hexdigest([ password_salt, otp_secret ].join(":"))
  end
end
