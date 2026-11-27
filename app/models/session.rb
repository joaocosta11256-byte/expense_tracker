class Session < ApplicationRecord
  IDLE_TIMEOUT = 7.days
  ABSOLUTE_TIMEOUT = 30.days
  # Writing on every request would be wasteful; an hour of slack doesn't matter against a 7-day window.
  ACTIVITY_REFRESH_INTERVAL = 1.hour

  belongs_to :user

  scope :expired, -> { where(updated_at: ...IDLE_TIMEOUT.ago).or(where(created_at: ...ABSOLUTE_TIMEOUT.ago)) }

  def expired?
    updated_at < IDLE_TIMEOUT.ago || created_at < ABSOLUTE_TIMEOUT.ago
  end

  def record_activity
    touch if updated_at < ACTIVITY_REFRESH_INTERVAL.ago
  end
end
