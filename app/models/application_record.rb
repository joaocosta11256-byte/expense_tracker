class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # What a decimal(10, 2) column holds. SQLite doesn't enforce it, and "1e400" would be stored as Infinity.
  AMOUNT_LIMIT = 100_000_000

  # Reads "12,50" as 12.50. Only with one or two decimals: in "1,000" the comma could separate thousands,
  # so it's left as typed and fails validation. Stripped because Rails only refuses "0x10" at the very start.
  def self.accepts_decimal_comma(*attributes)
    attributes.each do |attribute|
      define_method(:"#{attribute}=") do |value|
        super(value.is_a?(String) ? value.strip.sub(/\A(-?\d+),(\d{1,2})\z/, '\1.\2') : value)
      end
    end
  end

  # Checks what was typed: by the time a decimal(10, 2) attribute is read, 12.345 has been rounded to 12.35.
  # An amount that stays as it was saved is let through, so older records can still be edited.
  def self.validates_two_decimals(*attributes, **options)
    validates_each(*attributes, **options) do |record, attribute, _value|
      next unless record.public_send(:"#{attribute}_came_from_user?")

      typed = BigDecimal(record.public_send(:"#{attribute}_before_type_cast").to_s, exception: false)
      next if typed.nil? || typed.scale <= 2 || typed == record.attribute_in_database(attribute)

      record.errors.add(attribute, "must have at most two decimals")
    end
  end
end
