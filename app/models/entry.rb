class Entry < ApplicationRecord
  belongs_to :category
  belongs_to :recurring_entry, optional: true
  accepts_decimal_comma :amount
  validates :amount, presence: true, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }
  validates :date, presence: true
  validates :description, presence: true

  scope :in_month, ->(month_param) {
    date = begin
      Date.strptime(month_param.to_s, "%Y-%m")
    rescue Date::Error
      nil
    end
    date ? where(date: date.beginning_of_month..date.end_of_month) : all
  }

  CSV_HEADERS = %w[date description category kind amount].freeze

  def self.to_csv(entries)
    CSV.generate(headers: true) do |csv|
      csv << CSV_HEADERS
      entries.includes(:category).each do |entry|
        csv << [ entry.date.iso8601, entry.description, entry.category.name, entry.category.kind, entry.amount.to_s("F") ]
      end
    end
  end
end
