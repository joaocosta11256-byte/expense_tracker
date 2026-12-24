require "test_helper"

class SpendingInsights::UnusualExpensesTest < ActiveSupport::TestCase
  setup do
    @user = users(:newcomer)
    @food = @user.categories.create!(name: "Food", kind: "expense")
  end

  test "lists an expense of three times the median or more" do
    usual 10, 10, 10, 10, 10
    spend "2026-12-05", 29.99
    exact = spend "2026-12-06", 30

    unusual = list.sole
    assert_equal exact, unusual.entry
    assert_equal 10, unusual.median
    assert_equal 3, unusual.times
  end

  test "one huge expense in the past doesn't move the median" do
    usual 10, 10, 10, 10, 9000
    spend "2026-12-05", 30

    assert_equal 10, list.sole.median
  end

  test "the median of an even number is halfway between the two in the middle" do
    usual 40, 10, 12, 1, 8, 30
    spend "2026-12-05", 33

    assert_equal 11, list.sole.median
  end

  test "how many times the median is rounded down" do
    usual 10, 10, 10, 10, 10
    spend "2026-12-05", 39.9

    assert_equal BigDecimal("3.9"), list.sole.times
  end

  test "expenses under 20 euros are never unusual" do
    usual 1, 1, 1, 1, 1
    spend "2026-12-05", 19.99
    assert_empty list

    spend "2026-12-05", 20
    assert_equal 1, list.size
  end

  test "a category needs five expenses before the month" do
    usual 10, 10, 10, 10
    spend "2026-12-01", 10
    spend "2026-12-05", 500
    assert_empty list
    assert_not_predicate unusual_expenses, :enough_history?

    usual 10
    assert_equal 1, list.size
    assert_predicate unusual_expenses, :enough_history?
  end

  test "only the six months before count" do
    usual 10, 10, 10, 10
    spend "2026-05-31", 10
    spend "2026-12-05", 500
    assert_empty list

    spend "2026-06-01", 10
    assert_equal 1, list.size
  end

  test "only expenses of the period are listed" do
    usual 10, 10, 10, 10, 10
    spend "2026-11-30", 500
    spend "2026-12-23", 500

    assert_empty list
  end

  test "what recurring entries posted is neither listed nor counted" do
    usual 10, 10, 10, 10, 10
    7.times { spend "2026-11-05", 900, recurring_on: "2026-11-05" }
    spend "2026-12-05", 900, recurring_on: "2026-12-05"
    assert_empty list

    spend "2026-12-06", 30
    assert_equal 10, list.sole.median
  end

  test "each category is measured against itself" do
    rent = @user.categories.create!(name: "Rent", kind: "expense")
    usual 10, 10, 10, 10, 10
    usual 800, 800, 800, 800, 800, category: rent
    spend "2026-12-01", 850, category: rent
    food = spend "2026-12-01", 100

    assert_equal [ food ], list.map(&:entry)
  end

  test "income is never unusual" do
    salary = @user.categories.create!(name: "Salary", kind: "income")
    usual 10, 10, 10, 10, 10, category: salary
    spend "2026-12-01", 5000, category: salary

    assert_empty list
    assert_not_predicate unusual_expenses, :enough_history?
  end

  test "another user's expenses are neither listed nor counted" do
    rent = categories(:rent)
    usual 10, 10, 10, 10, 10, category: rent
    spend "2026-12-05", 500, category: rent

    assert_empty list
    assert_not_predicate unusual_expenses, :enough_history?
  end

  test "lists the five furthest above their median in euros" do
    usual 10, 10, 10, 10, 10
    [ 40, 90, 60, 50, 80, 70 ].each { |amount| spend "2026-12-05", amount }

    assert_equal [ 90, 80, 70, 60, 50 ], list.map { |unusual| unusual.entry.amount }
  end

  test "the order is by euros above the median, not by amount or by how many times" do
    rent = @user.categories.create!(name: "Rent", kind: "expense")
    trips = @user.categories.create!(name: "Trips", kind: "expense")
    usual 10, 10, 10, 10, 10
    usual 200, 200, 200, 200, 200, category: rent
    usual 100, 100, 100, 100, 100, category: trips
    spend "2026-12-05", 100
    spend "2026-12-05", 610, category: rent
    spend "2026-12-05", 550, category: trips

    assert_equal [ 550, 610, 100 ], list.map { |unusual| unusual.entry.amount }
  end

  # Only entries saved before amounts were limited to two decimals can have them
  test "amounts below a cent don't divide by zero" do
    usual 1, 1, 1, 1, 1
    @food.entries.where(date: "2026-11-05").update_all(amount: 0.001)
    spend "2026-12-05", 50

    assert_equal 50_000, list.sole.times
  end

  private
    def unusual_expenses
      SpendingInsights::UnusualExpenses.new(@user, Date.new(2026, 12, 1)..Date.new(2026, 12, 22))
    end

    def list = unusual_expenses.to_a

    def spend(date, amount, category: @food, **attributes)
      category.entries.create!(date: date, amount: amount, description: "Something", **attributes)
    end

    def usual(*amounts, category: @food)
      amounts.each { |amount| spend "2026-11-05", amount, category: category }
    end
end
