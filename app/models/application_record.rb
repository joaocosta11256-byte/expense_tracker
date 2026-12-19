class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # What a decimal(10, 2) column holds. SQLite doesn't enforce it, and "1e400" would be stored as Infinity.
  AMOUNT_LIMIT = 100_000_000
end
