require "test_helper"

class DashboardTotalsTest < ActiveSupport::TestCase
  setup do
    @user = users(:newcomer)
    @dashboard = Dashboard.new(@user, "2026-03")
  end

  test "expenses by category come with their colour, the largest first" do
    spend "Books", 10, color: "#111111"
    spend "Rent", 800, color: "#222222"
    spend "Salary", 2000, kind: "income"

    assert_equal [ [ "Rent", "#222222", 800 ], [ "Books", "#111111", 10 ] ], rows
  end

  test "categories with the same name stay apart" do
    spend "Food", 10, color: "#111111"
    spend "Food", 20, color: "#222222"

    assert_equal [ [ "Food", "#222222", 20 ], [ "Food", "#111111", 10 ] ], rows
  end

  test "a colour doesn't change when other categories come and go" do
    spend "Books", 10
    before = rows.first
    spend "Atlas", 500
    assert_includes Dashboard.new(@user, "2026-03").expenses_by_category.map { |row| [ row.name, row.color, row.total ] }, before
  end

  test "budgets come by name, with what was spent in the month and the rounded percentage" do
    spend "Rent", 804, budget_limit: 1000
    spend "Food", 25.5, budget_limit: 100

    assert_equal [ [ "Food", 100, 25.5, 26 ], [ "Rent", 1000, 804, 80 ] ], budget_rows
  end

  test "a budget without spending in the month is at zero" do
    category = spend "Food", 10, budget_limit: 100
    category.entries.sole.update!(date: Date.new(2026, 2, 28))

    assert_equal [ [ "Food", 100, 0, 0 ] ], budget_rows
  end

  test "budgets leave out categories without a limit, income and other people's" do
    spend "Books", 10
    spend "Salary", 2000, kind: "income", budget_limit: 100
    categories(:rent).update!(budget_limit: 1000)

    assert_empty budget_rows
  end

  test "budgets with the same name stay apart" do
    spend "Food", 10, budget_limit: 100
    spend "Food", 20, budget_limit: 50

    assert_equal [ [ "Food", 50, 20, 40 ], [ "Food", 100, 10, 10 ] ], budget_rows.sort_by(&:second)
  end

  test "budgets take one query for the categories and one for all the totals" do
    3.times { |n| spend "Category #{n}", 10, budget_limit: 100 }

    assert_queries_count(2) { assert_equal 3, @dashboard.budgets.size }
    assert_empty capture_notifications("sql.active_record") { @dashboard.expenses_by_category }
  end

  private
    def spend(name, amount, kind: "expense", **attributes)
      category = @user.categories.create!(name: name, kind: kind, **attributes)
      category.entries.create!(amount: amount, date: Date.new(2026, 3, 10), description: "Test")
      category
    end

    def rows
      @dashboard.expenses_by_category.map { |row| [ row.name, row.color, row.total ] }
    end

    def budget_rows
      @dashboard.budgets.map { |budget| [ budget.name, budget.limit, budget.spent, budget.percentage ] }
    end
end
