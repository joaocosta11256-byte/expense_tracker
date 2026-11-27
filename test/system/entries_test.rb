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
end
