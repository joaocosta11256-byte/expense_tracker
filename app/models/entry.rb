class Entry < ApplicationRecord
  belongs_to :category
  belongs_to :recurring_entry, optional: true

  # Set through Entry::Receipt.attach, which checks the file first
  has_one_attached :receipt do |receipt|
    receipt.variant :thumbnail, resize_to_limit: [ 240, 240 ], format: :webp
  end
  accepts_decimal_comma :amount
  validates :amount, presence: true, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }
  validates_two_decimals :amount
  validates :date, presence: true
  validates_date_range :date
  validates :description, presence: true

  scope :in_month, ->(month_param) {
    date = begin
      Date.strptime(month_param.to_s, "%Y-%m")
    rescue Date::Error
      nil
    end
    date ? where(date: date.beginning_of_month..date.end_of_month) : all
  }

  def receipt_thumbnail? = receipt.attached? && receipt.image? && Receipt::Image.available?

  CSV_HEADERS = %w[date description category kind amount].freeze

  FORMULA_TRIGGERS = [ "=", "+", "-", "@", "\t", "\r" ].freeze

  def self.to_csv(entries)
    CSV.generate(headers: true) do |csv|
      csv << CSV_HEADERS
      entries.includes(:category).each do |entry|
        csv << [ entry.date.iso8601, csv_safe(entry.description), csv_safe(entry.category.name), entry.category.kind, entry.amount.to_s("F") ]
      end
    end
  end

  # A spreadsheet runs a cell starting with one of these as a formula; the quote makes it text.
  def self.csv_safe(text)
    text = text.to_s
    text.start_with?(*FORMULA_TRIGGERS) ? "'#{text}" : text
  end
  private_class_method :csv_safe
end
