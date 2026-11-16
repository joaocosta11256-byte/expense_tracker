require "application_system_test_case"

class AuthenticationTest < ApplicationSystemTestCase
  test "signing up, signing out and signing back in" do
    visit new_registration_url
    fill_in "Email address", with: "newcomer@example.com"
    fill_in "Password", with: "password123"
    fill_in "Confirm password", with: "password123"
    click_on "Create account"

    assert_text "Welcome! Your account has been created."
    assert_text "newcomer@example.com"

    click_on "Sign out"
    assert_selector "h1", text: "Sign in"

    fill_in "Email address", with: "newcomer@example.com"
    fill_in "Password", with: "password123"
    click_on "Sign in"
    assert_selector "h1", text: "Dashboard"
  end

  test "wrong password keeps the user on the sign in page" do
    visit new_session_url
    fill_in "Email address", with: users(:one).email_address
    fill_in "Password", with: "wrong-password"
    click_on "Sign in"

    assert_text "Try another email address or password."
  end
end
