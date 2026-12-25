# A template that posts an Entry every month or year. PostRecurringEntriesJob does the posting.
class RecurringEntry < ApplicationRecord
  MONTHS_BETWEEN = { "monthly" => 1, "yearly" => 12 }.freeze

  belongs_to :category
  has_many :entries, dependent: :nullify

  accepts_decimal_comma :amount

  validates :amount, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }
  validates_two_decimals :amount
  validates :description, :starts_on, presence: true
  validates_date_range :starts_on
  validates :frequency, inclusion: { in: MONTHS_BETWEEN.keys }
  validates :active, inclusion: [ true, false ]

  before_save :reschedule, if: -> { starts_on_changed? || frequency_changed? || (active_changed? && active?) }

  scope :due, -> { where(active: true, next_due_on: ..Date.current) }

  # Safe to run at any time and more than once: the lock reloads next_due_on, and a unique index on
  # entries backs it up. Catches up on every occurrence missed while the app was down.
  def post_due_entries
    with_lock do
      while active? && next_due_on <= Date.current
        entries.create!(category: category, amount: amount, description: description, date: next_due_on, recurring_on: next_due_on)
        self.last_posted_on = next_due_on
        self.next_due_on = occurrence_on_or_after(next_due_on.next_day)
      end
      save!
    end
  end

  # Posts what is already due on the old terms, then applies the change. Locked throughout, so the job
  # can't post in between and leave the new schedule based on old dates.
  def revise(attributes)
    with_lock do
      post_due_entries
      update(attributes) && post_due_entries
    end
  end

  private
    def reschedule
      self.next_due_on = occurrence_on_or_after([ Date.current, last_posted_on&.next_day ].compact.max)
    end

    # Always counted from starts_on, so a 31st that fell on 28 February goes back to the 31st in March
    def occurrence_on_or_after(date)
      step = MONTHS_BETWEEN.fetch(frequency)
      months_apart = (date.year * 12 + date.month) - (starts_on.year * 12 + starts_on.month)
      count = [ months_apart / step, 0 ].max
      count += 1 while starts_on >> (count * step) < date
      starts_on >> (count * step)
    end
end
