require "test_helper"

class SpendingInsightsTest < ActiveSupport::TestCase
  # Has no fixture entries, so every total comes from the test itself
  setup do
    @user = users(:newcomer)
    @food = @user.categories.create!(name: "Food", kind: "expense")
    @fun = @user.categories.create!(name: "Fun", kind: "expense")
  end

  test "a missing or malformed month falls back to the current one" do
    [ nil, "", "nonsense", "2026-13", "2026-1", "12026-01", "-2026-01", "2026-11\n", [ "2026-11" ], { "a" => "b" } ].each do |month|
      assert_equal "2026-12", insights(month).month_param, "for #{month.inspect}"
    end
    assert_equal "2026-11", insights("2026-11").month_param
  end

  test "a month that hasn't started is in the future" do
    assert_predicate insights("2027-01"), :future?
    assert_not_predicate insights("2026-12"), :future?
    assert_not_predicate insights("2026-11"), :future?
  end

  test "the current month is compared up to today, on the same days of the months before" do
    spend "2026-10-22", 100
    spend "2026-10-23", 900
    spend "2026-11-01", 200
    spend "2026-11-30", 900
    spend "2026-12-22", 180
    history_starts "2026-10-01"

    assert_equal Date.new(2026, 12, 1)..Date.new(2026, 12, 22), insights.period
    assert_equal 180, insights.spent
    assert_equal 150, insights.average
    assert_equal 30, insights.difference
    assert_equal 20, insights.percentage
  end

  test "entries dated after today are not spent yet" do
    spend "2026-12-22", 10
    spend "2026-12-23", 500

    assert_equal 10, insights.spent
  end

  test "a past month is compared whole" do
    history_starts "2026-08-01"
    spend "2026-08-31", 100
    spend "2026-09-30", 100
    spend "2026-10-31", 100
    spend "2026-11-30", 40

    past = insights("2026-11")
    assert_equal Date.new(2026, 11, 1)..Date.new(2026, 11, 30), past.period
    assert_equal 40, past.spent
    assert_equal 100, past.average
    assert_equal(-60, past.difference)
    assert_equal(-60, past.percentage)
  end

  test "the last day of a month compares whole months, however long" do
    history_starts "2026-01-01"
    spend "2026-03-31", 90
    spend "2026-02-28", 60
    spend "2026-04-30", 75

    last_day = insights(today: Date.new(2026, 4, 30))
    assert_not_predicate last_day, :partial?
    assert_equal 75, last_day.average
  end

  test "a day February doesn't have compares with the whole of February" do
    history_starts "2025-12-01"
    spend "2026-01-30", 100
    spend "2026-01-31", 900
    spend "2026-02-28", 50
    spend "2026-03-01", 700
    spend "2026-03-30", 80

    late_march = insights(today: Date.new(2026, 3, 30))
    assert_predicate late_march, :partial?
    assert_equal [ Date.new(2026, 1, 1), Date.new(2026, 2, 1) ], late_march.baseline_months
    assert_equal 75, late_march.average
  end

  test "January is compared with the end of the year before" do
    history_starts "2025-10-01"
    spend "2025-10-05", 30
    spend "2025-11-05", 60
    spend "2025-12-05", 90
    spend "2026-01-05", 60

    january = insights(today: Date.new(2026, 1, 10))
    assert_equal [ Date.new(2025, 10, 1), Date.new(2025, 11, 1), Date.new(2025, 12, 1) ], january.baseline_months
    assert_equal 60, january.average
    assert_equal 0, january.percentage
  end

  test "months before the three compared are left out" do
    history_starts "2026-01-01"
    spend "2026-08-05", 9000
    [ 9, 10, 11 ].each { |month| spend "2026-#{month}-05", 50 }

    assert_equal 50, insights.average
  end

  test "a month without expenses is left out of the average instead of counting as zero" do
    history_starts "2026-08-01"
    spend "2026-09-05", 100
    earn "2026-10-05", 100
    spend "2026-11-05", 200

    assert_equal [ Date.new(2026, 9, 1), Date.new(2026, 11, 1) ], insights.baseline_months
    assert_equal 150, insights.average
  end

  test "a month with expenses only later on still counts, as zero so far" do
    history_starts "2026-09-01"
    spend "2026-10-30", 100
    spend "2026-11-05", 100

    assert_equal 2, insights.baseline_months.size
    assert_equal 50, insights.average
  end

  test "the month of the first entry only counts when it starts on the 1st" do
    spend "2026-09-02", 100
    spend "2026-10-05", 50
    spend "2026-11-05", 50
    assert_equal [ Date.new(2026, 10, 1), Date.new(2026, 11, 1) ], insights.baseline_months

    history_starts "2026-09-01"
    assert_equal 3, insights.baseline_months.size
  end

  test "one month of history is not enough to compare" do
    history_starts "2026-10-01"
    spend "2026-11-05", 50
    spend "2026-12-05", 500

    assert_not_predicate insights, :comparable?
    assert_nil insights.average
    assert_nil insights.difference
    assert_nil insights.percentage
    assert_empty insights.increases
    assert_equal 500, insights.spent
  end

  test "an account without entries has nothing to show" do
    assert_equal 0, insights.spent
    assert_not_predicate insights, :comparable?
    assert_empty insights.increases
    assert_equal 0, insights.recurring_spent
    assert_nil insights.recurring_percentage
  end

  test "there is no percentage over an average of zero" do
    history_starts "2026-10-01"
    spend "2026-10-30", 100
    spend "2026-11-30", 100
    spend "2026-12-05", 40

    assert_predicate insights, :comparable?
    assert_equal 0, insights.average
    assert_equal 40, insights.difference
    assert_nil insights.percentage
  end

  test "income is ignored" do
    history_starts "2026-10-01"
    spend "2026-10-05", 10
    spend "2026-11-05", 10
    earn "2026-12-05", 5000

    assert_equal 0, insights.spent
    assert_empty insights.increases
  end

  test "another user's entries are ignored" do
    entries(:groceries).update!(date: "2026-11-05")

    entries(:landlord).update!(date: "2026-12-05", recurring_on: "2026-12-05")
    assert_equal 0, insights.spent
    assert_empty insights.baseline_months
    assert_equal 0, insights.recurring_spent
  end

  test "another user's older entries don't make the history start earlier" do
    entries(:landlord).update!(date: "2020-01-01")
    spend "2026-10-02", 50
    spend "2026-11-05", 50

    assert_equal [ Date.new(2026, 11, 1) ], insights.baseline_months
  end

  test "lists the categories that rose the most in euros, three at most" do
    amounts = { "A" => 30, "B" => 60, "C" => 40, "D" => 50 }
    amounts.each do |name, rise|
      category = @user.categories.create!(name: name, kind: "expense")
      spend "2026-10-05", 100, category
      spend "2026-11-05", 100, category
      spend "2026-12-05", 100 + rise, category
    end
    history_starts "2026-10-01"

    assert_equal %w[B D C], insights.increases.map { |increase| increase.category.name }
    first = insights.increases.first
    assert_equal [ 160, 100, 60, 60 ], [ first.spent, first.average, first.difference, first.percentage ]
  end

  test "a rise needs both 20% and 10 euros" do
    { [ 50, 60 ] => true, [ 50, 59.99 ] => false, [ 100, 120 ] => true, [ 100, 119.99 ] => false, [ 20, 29 ] => false }.each do |(before, now), listed|
      Entry.where(category: @user.categories).delete_all
      history_starts "2026-10-01"
      spend "2026-10-05", before
      spend "2026-11-05", before
      spend "2026-12-05", now

      assert_equal listed, insights.increases.any?, "#{before} to #{now}"
    end
  end

  test "totals are rounded to cents, since SQLite adds up as floats" do
    spend "2026-12-05", 181.76
    spend "2026-12-05", 481.08

    assert_equal BigDecimal("662.84"), insights.spent
  end

  test "recurring totals are rounded to cents" do
    post_recurring "2026-12-05", 181.76
    post_recurring "2026-12-05", 481.08

    assert_equal BigDecimal("662.84"), insights.recurring_spent
  end

  test "averages are rounded to cents and percentages to the nearest unit" do
    history_starts "2026-09-01"
    spend "2026-09-05", 100
    spend "2026-10-05", 100
    spend "2026-11-05", 101
    spend "2026-12-05", 150

    assert_equal BigDecimal("100.33"), insights.average
    assert_equal 50, insights.percentage
  end

  test "a category with nothing in the months compared has no percentage" do
    history_starts "2026-10-01"
    spend "2026-10-05", 10
    spend "2026-11-05", 10
    spend "2026-12-05", 70, @fun

    increase = insights.increases.sole
    assert_equal @fun, increase.category
    assert_equal 0, increase.average
    assert_nil increase.percentage
  end

  test "categories sharing a name are kept apart" do
    namesake = @user.categories.create!(name: "Food", kind: "expense")
    history_starts "2026-10-01"
    spend "2026-10-05", 100
    spend "2026-11-05", 100
    spend "2026-12-05", 100, namesake

    assert_equal [ namesake ], insights.increases.map(&:category)
  end

  test "deleting a category takes its history with it" do
    history_starts "2026-10-01"
    [ 10, 11, 12 ].each do |month|
      spend "2026-#{month}-05", 50
      spend "2026-#{month}-05", 500, @fun
    end
    @fun.destroy!

    assert_equal 50, insights.spent
    assert_equal 50, insights.average
  end

  test "the recurring share counts what recurring entries posted in the period" do
    spend "2026-12-05", 100
    post_recurring "2026-12-01", 200
    post_recurring "2026-12-28", 700
    post_recurring "2026-11-01", 700

    assert_equal 200, insights.recurring_spent
    assert_equal 66, insights.recurring_percentage
  end

  test "deleting a recurring entry keeps what it posted in the share" do
    post_recurring("2026-12-01", 200).recurring_entry.destroy!

    assert_equal 200, insights.recurring_spent
    assert_equal 100, insights.recurring_percentage
  end

  test "recurring income is not part of the share" do
    spend "2026-12-05", 100
    post_recurring "2026-12-01", 2000, income

    assert_equal 0, insights.recurring_spent
    assert_equal 0, insights.recurring_percentage
  end

  test "forecasts what was spent so far plus the average spent after this day" do
    history_starts "2026-10-01"
    spend "2026-10-22", 900
    spend "2026-10-23", 100
    spend "2026-11-30", 50
    spend "2026-12-05", 200

    forecast = insights.forecast
    assert_equal 75, forecast.rest
    assert_equal 275, forecast.total
    assert_not_predicate forecast, :recorded?
  end

  test "expenses already recorded for later in the month replace a smaller average" do
    history_starts "2026-10-01"
    spend "2026-10-25", 100
    spend "2026-11-25", 100
    spend "2026-12-05", 200
    spend "2026-12-28", 100
    assert_equal 300, insights.forecast.total
    assert_not_predicate insights.forecast, :recorded?

    spend "2026-12-31", 0.01
    assert_equal BigDecimal("300.01"), insights.forecast.total
    assert_predicate insights.forecast, :recorded?
  end

  test "a month too short to have later days adds nothing to the forecast" do
    history_starts "2026-01-01"
    spend "2026-01-31", 100
    spend "2026-02-28", 60
    spend "2026-03-01", 500
    spend "2026-03-30", 10

    assert_equal 50, insights(today: Date.new(2026, 3, 30)).forecast.rest
  end

  test "only an unfinished month with enough history has a forecast" do
    history_starts "2026-08-01"
    [ 8, 9, 10, 11 ].each { |month| spend "2026-#{month}-05", 50 }

    assert_not_nil insights.forecast
    assert_nil insights("2026-11").forecast
    assert_nil insights(today: Date.new(2026, 12, 31)).forecast
    assert_nil insights("2027-01").forecast

    Entry.where(category: @food, date: "2026-10-01"..).delete_all
    assert_nil insights.forecast
  end

  private
    def insights(month = nil, today: Date.new(2026, 12, 22))
      SpendingInsights.new(@user, month, today: today)
    end

    def income
      @income ||= @user.categories.create!(name: "Salary", kind: "income")
    end

    def spend(date, amount, category = @food)
      category.entries.create!(date: date, amount: amount, description: "Something")
    end

    def earn(date, amount)
      spend(date, amount, income)
    end

    # An income entry, so the history starts here without changing any total
    def history_starts(date)
      earn(date, 1)
    end

    def post_recurring(date, amount, category = @food)
      recurring_entry = category.recurring_entries.create!(description: "Rent", amount: amount, frequency: "monthly", starts_on: date)
      recurring_entry.entries.create!(category: category, date: date, recurring_on: date, amount: amount, description: "Rent")
    end
end
