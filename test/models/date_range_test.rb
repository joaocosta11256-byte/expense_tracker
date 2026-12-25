require "test_helper"

class DateRangeTest < ActiveSupport::TestCase
  TOO_EARLY = [ "0026-03-05", "26-03-05", "1969-12-31" ].freeze
  EARLY = "must be greater than or equal to 1970-01-01"
  LATE = "must be less than or equal to 2027-12-31"

  setup { travel_to Time.zone.local(2026, 12, 24, 12) }

  test "entries and recurring entries take dates from 1970 to the end of next year" do
    [ [ Entry, :date ], [ RecurringEntry, :starts_on ] ].each do |model, field|
      TOO_EARLY.each { |date| assert_equal [ EARLY ], errors_for(model, field, date), "#{model} #{date}" }
      [ "2028-01-01", "2062-03-05", "20266-01-01" ].each { |date| assert_equal [ LATE ], errors_for(model, field, date), "#{model} #{date}" }
      [ "1970-01-01", "2026-12-24", "2027-12-31" ].each { |date| assert_empty errors_for(model, field, date), "#{model} #{date}" }
      assert_equal [ "can't be blank" ], errors_for(model, field, "")
    end
  end

  test "the last year accepted moves with the calendar" do
    travel_to Time.zone.local(2027, 1, 1, 12)
    assert_empty errors_for(Entry, :date, "2028-12-31")
  end

  test "money can be put into a goal on the current day, whatever day the app started" do
    travel_to Time.zone.local(2050, 1, 1, 12)
    assert_empty errors_for(SavingsContribution, :date, "2050-01-01")
    assert_equal [ "must be less than or equal to 2050-01-01" ], errors_for(SavingsContribution, :date, "2050-01-02")
  end

  test "money put into a goal or taken out can't be dated before 1970" do
    TOO_EARLY.each { |date| assert_equal [ EARLY ], errors_for(SavingsContribution, :date, date), date }
    assert_empty errors_for(SavingsContribution, :date, "1970-01-01")
    assert_equal [ "can't be blank" ], errors_for(SavingsContribution, :date, "")
  end

  test "a goal's target date can be up to a hundred years away" do
    assert_empty errors_for(SavingsGoal, :target_date, "2126-12-24")
    [ "2126-12-25", "20266-01-01" ].each do |date|
      assert_equal [ "must be less than or equal to 2126-12-24" ], errors_for(SavingsGoal, :target_date, date), date
    end
    assert_empty errors_for(SavingsGoal, :target_date, "")
  end

  test "an entry saved with a date out of range can be edited while the date stays the same" do
    entry = entries(:groceries)
    entry.update_columns(date: "0026-03-05")

    assert entry.reload.update(date: "0026-03-05", description: "Market")
    assert_not entry.update(date: "0027-03-05")
    assert entry.reload.update(date: "2026-03-05")
    assert_not entry.update(date: "")
    assert_equal [ "can't be blank" ], entry.errors[:date]
  end

  test "a recurring entry that started out of range is still posted and revised" do
    [ "0026-03-05", "2062-03-05" ].each do |starts_on|
      recurring = RecurringEntry.create!(category: categories(:food), amount: 30, description: "Streaming", frequency: "monthly", starts_on: "2026-12-24")
      recurring.update_columns(starts_on: starts_on)

      assert_difference("Entry.count", 1) { recurring.reload.post_due_entries }
      assert recurring.revise(amount: 45), starts_on
      assert_not recurring.revise(starts_on: "0027-03-05"), starts_on
    end
  end

  private
    def errors_for(model, field, value)
      record = model.new(field => value)
      record.validate
      record.errors[field]
    end
end
