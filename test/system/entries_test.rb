require "application_system_test_case"

class EntriesTest < ApplicationSystemTestCase
  test "signing in and creating an entry from the entries list" do
    sign_in_through_form(users(:one))

    click_on "Entries"
    click_on "New entry"

    fill_in "Amount", with: "42.50"
    fill_in "Date", with: Date.current
    fill_in "Description", with: "Weekly market"
    select "Food", from: "Category"
    click_on "Create Entry"

    assert_text "Entry was successfully created."
    assert_text "Weekly market"

    click_on "Back to entries"
    assert_text "Weekly market"
  end

  test "editing an entry inline without leaving the list" do
    sign_in_through_form(users(:one))
    click_on "Entries"
    mark_page

    within("turbo-frame#entry_#{entries(:groceries).id}") do
      click_on "Edit"
      fill_in "Description", with: "Corner shop"
      click_on "Update Entry"
      assert_text "Corner shop"
      assert_no_button "Update Entry"
    end

    assert_current_path entries_path
    assert page_not_reloaded?
  end

  test "saving from the full edit page still redirects to the entry" do
    sign_in_through_form(users(:one))
    click_on "Entries"
    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Show" }
    click_on "Edit this entry"

    fill_in "Description", with: "Market run"
    click_on "Update Entry"

    assert_text "Entry was successfully updated."
    assert_selector "h1", text: "Showing entry"
    assert_text "Market run"
  end

  test "cancelling an inline edit puts the row back" do
    sign_in_through_form(users(:one))
    click_on "Entries"

    within("turbo-frame#entry_#{entries(:groceries).id}") do
      click_on "Edit"
      click_on "Cancel"
      assert_text "Groceries"
      assert_no_button "Update Entry"
    end
  end

  test "deleting an entry removes its row without leaving the list" do
    sign_in_through_form(users(:one))
    click_on "Entries"
    mark_page

    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Destroy" }
    within("dialog[open]") { click_on "Delete" }

    assert_no_selector "turbo-frame#entry_#{entries(:groceries).id}"
    assert_current_path entries_path
    assert page_not_reloaded?
  end
end
