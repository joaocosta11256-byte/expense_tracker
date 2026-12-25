# Money put into a goal, or taken out of it, in which case the amount is stored as negative.
class SavingsContribution < ApplicationRecord
  belongs_to :savings_goal, inverse_of: :contributions

  accepts_decimal_comma :amount

  # The amount is always entered as a positive number; this says which way the money goes
  attribute :withdrawal, :boolean, default: false

  validates :amount, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }, on: :create
  validates_two_decimals :amount, on: :create
  validates :date, comparison: { greater_than_or_equal_to: EARLIEST_DATE, less_than_or_equal_to: -> { Date.current } }
  validate :goal_has_enough, on: :create, if: :withdrawal

  # After validation, so the check sees the amount as it was typed
  before_create -> { self.amount = -amount }, if: :withdrawal
  before_destroy :keep_goal_from_going_negative, unless: :destroyed_by_association

  private
    def goal_has_enough
      return unless savings_goal && amount

      errors.add(:amount, "is more than this goal has saved") if amount > savings_goal.saved_amount
    end

    def keep_goal_from_going_negative
      throw :abort if (savings_goal.saved_amount - amount).negative?
    end
end
