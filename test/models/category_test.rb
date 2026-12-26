require "test_helper"

class CategoryTest < ActiveSupport::TestCase
  test "budget_limit must be positive when present" do
    refute users(:one).categories.new(name: "X", kind: "expense", budget_limit: -5).valid?
    refute users(:one).categories.new(name: "X", kind: "expense", budget_limit: 0).valid?
    assert users(:one).categories.new(name: "X", kind: "expense", budget_limit: 50).valid?
    assert users(:one).categories.new(name: "X", kind: "expense").valid?
  end

  test "budget_limit must fit its column" do
    assert_not users(:one).categories.new(name: "X", kind: "expense", budget_limit: "1e400").valid?
    assert_not users(:one).categories.new(name: "X", kind: "expense", budget_limit: 100_000_000).valid?
    assert users(:one).categories.new(name: "X", kind: "expense", budget_limit: "99999999.99").valid?
  end

  test "a new category gets the first suggested colour that is free" do
    category = users(:one).categories.create!(name: "Books", kind: "expense")
    assert_equal Category::Color::SUGGESTED.values.third, category.color
  end

  test "colours used by other people don't count" do
    category = users(:newcomer).categories.create!(name: "Books", kind: "expense")
    assert_equal Category::Color::SUGGESTED.values.first, category.color
    assert_empty category.names_with_same_color
  end

  test "with every suggested colour taken, the least used one is repeated" do
    user = users(:newcomer)
    colors = Array.new(14) { |n| user.categories.create!(name: "Category #{n}", kind: "expense").color }
    assert_equal Category::Color::SUGGESTED.values, colors.first(12)
    assert_equal Category::Color::SUGGESTED.values.first(2), colors.last(2)

    user.categories.find_by!(name: "Category 4").destroy!
    assert_equal colors[4], user.categories.create!(name: "Late", kind: "income").color
  end

  test "any six-digit colour is accepted, whatever its case" do
    category = categories(:food)
    category.update!(color: "#ab12ef")
    assert_equal "#AB12EF", category.reload.color
  end

  test "anything else is refused as a colour" do
    [ "red", "#FFF", "#12345G", "#1234567", "123456", "#00549C;background:url(//evil.test)", "url(//evil.test)",
      "</script><script>alert(1)</script>", "#00549C\n", "\n#00549C", " #00549C", "#00549C\nx", "", nil ].each do |value|
      category = categories(:food)
      category.color = value
      assert_not category.valid?, value.inspect
      assert category.errors[:color].any?, value.inspect
    end
  end

  test "a new category with a bad colour is refused, not given another one" do
    [ "red", "" ].each { |color| assert_not users(:one).categories.new(name: "Books", kind: "expense", color: color).valid?, color }
  end

  test "names the person's other categories with the same colour" do
    categories(:rent).update!(color: categories(:food).color)
    assert_empty categories(:food).names_with_same_color

    books = users(:one).categories.create!(name: "Books", kind: "expense", color: categories(:food).color)
    assert_equal [ "Food" ], books.names_with_same_color
    assert_equal [ "Books" ], categories(:food).names_with_same_color
    assert_equal [ "Books", "Food" ], users(:one).categories.new(color: books.color).names_with_same_color
  end
end
