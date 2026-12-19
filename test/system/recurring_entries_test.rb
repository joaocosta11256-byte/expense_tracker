require "application_system_test_case"

class RecurringEntriesTest < ApplicationSystemTestCase
  test "setting up a recurring entry posts today's entry, and it can be paused" do
    sign_in_through_form(users(:one))
    click_on "Recurring"
    click_on "New recurring entry"

    fill_in "Amount", with: "12.50"
    fill_in "Description", with: "Music streaming"
    select "Food", from: "Category"
    select "Monthly", from: "Frequency"
    fill_in "Starts on", with: Date.current
    click_on "Create Recurring entry"

    assert_text "Recurring entry was successfully created."
    within("#recurring_entry_#{RecurringEntry.last.id}") { click_on "Edit" }
    uncheck "Active"
    click_on "Update Recurring entry"

    within("#recurring_entry_#{RecurringEntry.last.id}") { assert_text "Paused" }

    click_on "Entries"
    assert_text "Music streaming"
  end
end
