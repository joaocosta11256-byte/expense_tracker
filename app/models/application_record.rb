class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # What a decimal(10, 2) column holds. SQLite doesn't enforce it, and "1e400" would be stored as Infinity.
  AMOUNT_LIMIT = 100_000_000

  # Reads "12,50" as 12.50. Only with one or two decimals: in "1,000" the comma could separate thousands,
  # so it's left as typed and fails validation.
  def self.accepts_decimal_comma(*attributes)
    attributes.each do |attribute|
      define_method(:"#{attribute}=") do |value|
        super(value.is_a?(String) ? value.sub(/\A(\s*-?\d+),(\d{1,2}\s*)\z/, '\1.\2') : value)
      end
    end
  end
end
