# Password rules following NIST SP 800-63B: a length floor plus a check against known
# common passwords and predictable patterns, and no composition rules (they push people
# towards "Password1!").
module User::PasswordPolicy
  extend ActiveSupport::Concern

  MINIMUM_LENGTH = 12
  # SecLists 10k-most-common.txt (MIT), see config/security/common_passwords.txt
  COMMON_PASSWORDS = Rails.root.join("config/security/common_passwords.txt").readlines(chomp: true).to_set.freeze
  LEET_FROM = "@4310$5!7".freeze
  LEET_TO   = "aaeiossit".freeze

  included do
    # nil means "not being changed"; whitespace-only must still be validated
    with_options unless: -> { password.nil? } do
      validate :password_is_long_enough
      validate :password_is_not_predictable
      validate :password_excludes_email_name
    end
  end

  private
    def password_is_long_enough
      if password.strip.length < MINIMUM_LENGTH
        errors.add(:password, "is too short (minimum is #{MINIMUM_LENGTH} characters)")
      end
    end

    def password_is_not_predictable
      normalized = password.strip.downcase
      # Strip digits/symbols at the edges so "Password1234!" counts as "password"
      core = normalized.gsub(/\A[^a-z]+|[^a-z]+\z/, "")
      candidates = [ normalized, core, core.tr(LEET_FROM, LEET_TO) ]

      if candidates.any? { |candidate| COMMON_PASSWORDS.include?(candidate) } ||
          normalized.match?(/\A\d+\z/) ||
          normalized.match?(/\A(.{1,8})\1+\z/)
        errors.add(:password, "is too common, choose something harder to guess")
      end
    end

    def password_excludes_email_name
      name = email_address.to_s.split("@").first.to_s
      if name.length >= 4 && password.downcase.include?(name)
        errors.add(:password, "must not contain your email address")
      end
    end
end
