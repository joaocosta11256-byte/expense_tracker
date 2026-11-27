require "application_system_test_case"

class AuthenticationTest < ApplicationSystemTestCase
  test "signing up, signing out and signing back in" do
    visit new_registration_url
    fill_in "Email address", with: "newcomer@example.com"
    fill_in "Password", with: "a-long-passphrase"
    fill_in "Confirm password", with: "a-long-passphrase"
    click_on "Create account"

    assert_text "Welcome! Your account has been created."
    assert_text "newcomer@example.com"

    click_on "Sign out"
    assert_selector "h1", text: "Sign in"

    fill_in "Email address", with: "newcomer@example.com"
    fill_in "Password", with: "a-long-passphrase"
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

  test "password rules give live feedback while typing" do
    visit new_registration_url
    fill_in "Email address", with: "maria@example.com"

    fill_in "Password", with: "maria-short"
    assert_selector "li.text-bark-400[data-rule=length]"
    assert_selector "li.text-bark-400[data-rule=email]"

    fill_in "Password", with: "correct-horse-battery"
    fill_in "Confirm password", with: "correct-horse-battery"
    assert_selector "li.text-pine-700[data-rule=length]"
    assert_selector "li.text-pine-700[data-rule=email]"
    assert_selector "li.text-pine-700[data-rule=match]"
  end

  test "a common password is rejected by the server" do
    visit new_registration_url
    fill_in "Email address", with: "maria@example.com"
    fill_in "Password", with: "password1234"
    fill_in "Confirm password", with: "password1234"
    click_on "Create account"

    assert_text "Password is too common"
  end
end
