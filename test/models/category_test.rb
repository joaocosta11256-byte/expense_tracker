require "test_helper"

class CategoryTest < ActiveSupport::TestCase
  test "budget_limit must be positive when present" do
    refute users(:one).categories.new(name: "X", kind: "expense", budget_limit: -5).valid?
    refute users(:one).categories.new(name: "X", kind: "expense", budget_limit: 0).valid?
    assert users(:one).categories.new(name: "X", kind: "expense", budget_limit: 50).valid?
    assert users(:one).categories.new(name: "X", kind: "expense").valid?
  end

  test "spent_in sums the category entries of the month" do
    month = Date.current.strftime("%Y-%m")
    assert_equal 25.5, categories(:food).spent_in(month)
    assert_equal 0, categories(:salary).spent_in(month)
  end

  test "budget_percentage returns nil without a limit" do
    assert_nil categories(:food).budget_percentage(Date.current.strftime("%Y-%m"))
  end

  test "budget_percentage computes rounded percentage of monthly spending" do
    food = categories(:food)
    food.update!(budget_limit: 100)
    assert_equal 26, food.budget_percentage(Date.current.strftime("%Y-%m")) # 25.5% → 26
  end

  test "budget_limit must fit its column" do
    assert_not users(:one).categories.new(name: "X", kind: "expense", budget_limit: "1e400").valid?
    assert_not users(:one).categories.new(name: "X", kind: "expense", budget_limit: 100_000_000).valid?
    assert users(:one).categories.new(name: "X", kind: "expense", budget_limit: "99999999.99").valid?
  end
end
