class RecoveryCode < ApplicationRecord
  belongs_to :user

  # The codes are random (about 50 bits), so a plain SHA-256 is enough: there's no
  # dictionary to try, and it lets a code be looked up directly.
  def self.digest(code)
    Digest::SHA256.hexdigest(code.strip.downcase)
  end
end
