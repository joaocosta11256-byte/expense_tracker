require "application_system_test_case"

class CategoriesTest < ApplicationSystemTestCase
  test "a budget and an entry typed with a decimal comma" do
    sign_in_through_form(users(:one))

    click_on "Categories"
    click_on "New category"
    fill_in "Name", with: "Books"
    select "expense", from: "Kind"
    fill_in "Budget limit", with: "12,50"
    click_on "Create Category"
    assert_text "Category was successfully created."
    assert_equal 12.5, Category.find_by!(name: "Books").budget_limit

    click_on "Entries"
    click_on "New entry"
    fill_in "Amount", with: "7,95"
    fill_in "Date", with: Date.current
    fill_in "Description", with: "Paperback"
    select "Books", from: "Category"
    click_on "Create Entry"
    assert_text "Entry was successfully created."
    assert_equal 7.95.to_d, Entry.find_by!(description: "Paperback").amount
  end
end
