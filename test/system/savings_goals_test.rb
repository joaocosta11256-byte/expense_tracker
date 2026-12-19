require "application_system_test_case"

class SavingsGoalsTest < ApplicationSystemTestCase
  test "creating a goal, adding money and withdrawing some shows the progress and projection" do
    sign_in_through_form(users(:one))
    click_on "Goals"
    click_on "New goal"

    fill_in "Name", with: "New laptop"
    fill_in "Target amount", with: "1000"
    click_on "Create Savings goal"
    assert_selector "h1", text: "New laptop"
    assert_text "0%"

    fill_in "Amount", with: "300"
    click_on "Add money"
    assert_text "30%"
    assert_text "At 300.00 € a month"

    fill_in "Amount", with: "50"
    click_on "Withdraw"
    assert_text "25%"

    click_on "Goals"
    assert_text "New laptop"
  end
end
