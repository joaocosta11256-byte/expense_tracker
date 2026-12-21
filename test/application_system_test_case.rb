require "test_helper"
require_relative "support/chrome_workarounds"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  private
    def sign_in_through_form(user, password: FIXTURE_PASSWORD)
      visit new_session_url
      fill_in "Email address", with: user.email_address
      fill_in "Password", with: password
      click_on "Sign in"
      enter_authentication_code(user)
    end

    # Clears the replay guard so a test can sign in more than once within 30 seconds
    def enter_authentication_code(user)
      assert_selector "h1", text: "Enter your code"
      user.update_column(:otp_last_used_at, nil)
      fill_in "Authentication code", with: ROTP::TOTP.new(user.reload.otp_secret).now
      click_on "Verify"
      # The form is not a Turbo visit, so a test that navigates straight away could cancel it
      assert_button "Sign out"
    end

    # A full page load wipes window state, so a surviving marker proves Turbo updated the page in place
    def mark_page
      execute_script("window.pageMarker = true")
    end

    def page_not_reloaded?
      evaluate_script("window.pageMarker") == true
    end

    # Plays the authenticator app: reads the key shown on the setup page
    def set_up_two_factor
      assert_selector "h1", text: "Set up two-factor authentication"
      secret = find("#otp_secret").text.delete(" ")
      fill_in "Code from the app", with: ROTP::TOTP.new(secret).now
      click_on "Turn on two-factor authentication"
      assert_selector "li.recovery-code", count: User::RECOVERY_CODE_COUNT
      click_on "I've saved them, continue"
    end
end
