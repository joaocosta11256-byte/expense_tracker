require "test_helper"

class DecimalCommaTest < ActiveSupport::TestCase
  FIELDS = [ [ Entry, :amount ], [ RecurringEntry, :amount ], [ Category, :budget_limit ],
             [ SavingsGoal, :target_amount ], [ SavingsGoal, :starting_amount ], [ SavingsContribution, :amount ] ].freeze

  test "every amount field takes a comma or a point before the cents" do
    FIELDS.each do |model, field|
      { "12,50" => 12.5, "12,5" => 12.5, " 1234,56 " => 1234.56, "12.50" => 12.5, "12" => 12 }.each do |typed, amount|
        record = model.new(field => typed)
        record.validate
        assert_equal amount.to_d, record.public_send(field), "#{model}##{field} #{typed}"
        assert_empty record.errors[field], "#{model}##{field} #{typed}"
      end
    end
  end

  test "a comma that could separate thousands is rejected instead of guessed" do
    FIELDS.each do |model, field|
      [ "1,000", "1,800.00", "1.234,56", "1,2,3", "12,", ",50", "12,50abc" ].each do |typed|
        record = model.new(field => typed)
        record.validate
        assert_includes record.errors[field], "is not a number", "#{model}##{field} #{typed}"
      end
    end
  end
end
