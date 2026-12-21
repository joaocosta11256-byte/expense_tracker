class Category < ApplicationRecord
  belongs_to :user
  has_many :entries, dependent: :destroy
  has_many :recurring_entries, dependent: :destroy
  has_many :categorization_rules, dependent: :destroy
  accepts_decimal_comma :budget_limit
  validates :name, presence: true
  validates :kind, inclusion: { in: %w[expense income], message: "%{value} is not a valid kind" }
  validates :budget_limit, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }, allow_nil: true

  def spent_in(month_param)
    entries.in_month(month_param).sum(:amount)
  end

  def budget_percentage(month_param)
    return nil if budget_limit.blank?
    (spent_in(month_param) / budget_limit * 100).round
  end
end
