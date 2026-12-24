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

  test "hexadecimal is refused, also after a space" do
    FIELDS.each do |model, field|
      [ "0x10", " 0x10", "\n-0x10" ].each do |typed|
        record = model.new(field => typed)
        record.validate
        assert_includes record.errors[field], "is not a number", "#{model}##{field} #{typed.inspect}"
      end
    end
  end

  test "more than two decimals are refused instead of rounded" do
    FIELDS.each do |model, field|
      [ "0.001", "0.005", "12.345", "1e-3", 12.345 ].each do |typed|
        record = model.new(field => typed)
        record.validate
        assert_includes record.errors[field], "must have at most two decimals", "#{model}##{field} #{typed}"
      end

      [ "0.01", "12.340", "1e2", 0.07 ].each do |typed|
        record = model.new(field => typed)
        record.validate
        assert_empty record.errors[field], "#{model}##{field} #{typed}"
      end
    end
  end

  test "saved amounts are checked against what was typed, not against what it rounds to" do
    [ recurring_entries(:gym), savings_goals(:holiday), categories(:food) ].zip(%i[amount target_amount budget_limit]).each do |record, field|
      record.update!(field => "12.35")
      assert_not record.reload.update(field => "12.345"), record.class.name
      assert_equal [ "must have at most two decimals" ], record.errors[field]
    end
  end
end
