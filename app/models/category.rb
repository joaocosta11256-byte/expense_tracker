class Category < ApplicationRecord
  belongs_to :user
  has_many :entries, dependent: :destroy
  has_many :recurring_entries, dependent: :destroy
  has_many :categorization_rules, dependent: :destroy
  accepts_decimal_comma :budget_limit
  normalizes :color, with: ->(color) { color.upcase }
  before_validation(on: :create) { self.color = user.categories.next_color if color.nil? && user }
  validates :name, presence: true
  # It ends up in style attributes and in the chart's script
  validates :color, format: { with: Color::FORMAT, message: "must be six digits, like #00549C" }
  validates :kind, inclusion: { in: %w[expense income], message: "%{value} is not a valid kind" }
  validates :budget_limit, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }, allow_nil: true
  validates_two_decimals :budget_limit

  # The first suggested colour that is free or, with all of them taken, the least used
  def self.next_color
    used = pluck(:color).tally
    Color::SUGGESTED.values.min_by.with_index { |color, index| [ used.fetch(color, 0), index ] }
  end

  def names_with_same_color
    user.categories.where(color: color).where.not(id: id).order(:name).pluck(:name)
  end

  def spent_in(month_param)
    entries.in_month(month_param).sum(:amount)
  end

  def budget_percentage(month_param)
    return nil if budget_limit.blank?
    (spent_in(month_param) / budget_limit * 100).round
  end
end
