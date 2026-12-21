# One line of an uploaded statement. The cells and the user's corrections are statement data, so they are encrypted.
class ImportRow < ApplicationRecord
  MAX_DESCRIPTION = 255
  CORRECTABLE = %w[date amount description].freeze

  belongs_to :import
  belongs_to :category, optional: true

  serialize :cells, coder: JSON
  encrypts :cells

  serialize :correction, coder: JSON
  encrypts :correction

  # What the user types in the correction form
  attribute :date, :string
  attribute :amount, :string
  attribute :description, :string
  accepts_decimal_comma :amount

  AMOUNT_FORMAT = /\A\s*-?\d+(\.\d{1,2})?\s*\z/

  validate :typed_values_fit_an_entry, on: :correction

  # `file` is what the statement says for this row. Only what differs from it is kept, so a blank field
  # goes back to the file's value.
  def correct(attributes, file:)
    assign_attributes(attributes)
    return false unless valid?(:correction)

    typed = CORRECTABLE.filter_map { |field| [ field, canonical(field) ] if self[field].present? }.to_h
    self.correction = typed.reject { |field, value| value == file[field] }.presence
    save!
  end

  private
    def typed_values_fit_an_entry
      validate_date if date.present?
      validate_amount if amount.present?
      errors.add(:description, "is longer than #{MAX_DESCRIPTION} characters") if description.to_s.strip.length > MAX_DESCRIPTION
    end

    def validate_date
      Statement::DateParser.parse(date)
    rescue Statement::Error
      errors.add(:date, "is not a valid date")
    end

    def validate_amount
      value = BigDecimal(amount.strip) if AMOUNT_FORMAT.match?(amount)
      if !value
        errors.add(:amount, "is not a number with at most two decimals")
      elsif value.zero?
        errors.add(:amount, "must not be zero")
      elsif value.abs >= AMOUNT_LIMIT
        errors.add(:amount, "is too large")
      end
    end

    def canonical(field)
      value = self[field].strip
      case field
      when "date" then Statement::DateParser.parse(value).iso8601
      when "amount" then BigDecimal(value).to_s("F")
      else value
      end
    end
end
