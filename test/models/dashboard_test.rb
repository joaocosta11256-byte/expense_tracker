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

  private
    def spend(name, amount, kind: "expense", **attributes)
      category = @user.categories.create!(name: name, kind: kind, **attributes)
      category.entries.create!(amount: amount, date: Date.new(2026, 3, 10), description: "Test")
    end

    def rows
      @dashboard.expenses_by_category.map { |row| [ row.name, row.color, row.total ] }
    end
end
