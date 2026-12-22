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

  test "choosing a colour with the keyboard, with warnings as it changes" do
    sign_in_through_form(users(:one))
    click_on "Categories"
    click_on "New category"
    fill_in "Name", with: "Books"
    assert_checked_field "Lavender", visible: :all
    assert_no_text "Already used by"

    find_field("Lavender", visible: :all).send_keys(:arrow_left)
    assert_checked_field "Ochre", visible: :all
    assert_selector "fieldset svg", count: 1
    assert_selector "label", text: "Ochre" do |label|
      label.has_css?("svg")
    end
    assert_text "Already used by Salary. You can still choose it."

    find_field("Ochre", visible: :all).send_keys(:arrow_right, :arrow_right)
    assert_checked_field "Plum", visible: :all
    assert_no_text "Already used by"
    find_field("Plum", visible: :all).send_keys(:enter)

    assert_text "Category was successfully created."
    assert_equal "#900078", Category.find_by!(name: "Books").color
  end

  test "a colour of one's own is selected by picking it, and warns when it is hard to see" do
    sign_in_through_form(users(:one))
    visit edit_category_url(categories(:food))
    assert_checked_field "Blue", visible: :all

    pick_color "#fffff0"
    assert_checked_field "Other colour", visible: :all
    assert_text "Hard to see on this background."

    pick_color "#9c780c"
    assert_text "Already used by Salary."
    assert_no_text "Hard to see on this background."

    click_on "Update Category"
    assert_text "Category was successfully updated."
    assert_selector "#color_warnings", text: "Already used by Salary."
    assert_equal "#9C780C", categories(:food).reload.color
  end

  private
    # The browser's own colour dialog can't be driven, so this does what it does when a colour is chosen
    def pick_color(color)
      execute_script(<<~JS, find_field("category[custom_color]"), color)
        arguments[0].value = arguments[1]
        arguments[0].dispatchEvent(new Event("input", { bubbles: true }))
        arguments[0].dispatchEvent(new Event("change", { bubbles: true }))
      JS
    end
end
