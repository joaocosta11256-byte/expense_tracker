require "application_system_test_case"

class DashboardTest < ApplicationSystemTestCase
  test "charts render after signing in through the form" do
    visit new_session_url
    fill_in "Email address", with: users(:one).email_address
    fill_in "Password", with: "fixture-passphrase-42"
    click_on "Sign in"

    assert_selector "h1", text: "Dashboard"
    assert_selector "canvas", count: 2
  end

  test "charts render after signing out and back in" do
    visit new_session_url
    fill_in "Email address", with: users(:one).email_address
    fill_in "Password", with: "fixture-passphrase-42"
    click_on "Sign in"
    assert_selector "canvas", count: 2

    click_on "Sign out"
    fill_in "Email address", with: users(:one).email_address
    fill_in "Password", with: "fixture-passphrase-42"
    click_on "Sign in"
    assert_selector "canvas", count: 2
  end

  test "charts render right after creating an account" do
    visit new_registration_url
    fill_in "Email address", with: "fresh@example.com"
    fill_in "Password", with: "a-long-passphrase"
    fill_in "Confirm password", with: "a-long-passphrase"
    click_on "Create account"

    assert_text "Welcome!"
    # A new account has no data, so Chartkick swaps "Loading..." for "No data" instead of drawing;
    # either way it only happens if the chart scripts were allowed to run
    assert_text "No data", count: 2
    assert_no_text "Loading..."
  end
end
