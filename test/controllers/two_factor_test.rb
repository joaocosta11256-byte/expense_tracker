require "test_helper"

class TwoFactorTest < ActionDispatch::IntegrationTest
  test "a correct password alone doesn't sign in" do
    sign_in_with_password users(:one)

    assert_redirected_to new_two_factor_challenge_path
    assert_nil cookies[:session_id].presence
    get root_path
    assert_redirected_to new_session_path
  end

  test "a valid code completes the sign in and keeps the original destination" do
    get entries_path
    sign_in_with_password users(:one)

    post two_factor_challenge_path, params: { code: current_code(users(:one)) }
    assert_redirected_to entries_url
    assert cookies[:session_id].present?
  end

  test "a wrong code keeps the user out" do
    sign_in_with_password users(:one)

    post two_factor_challenge_path, params: { code: "000000" }
    assert_redirected_to new_two_factor_challenge_path
    assert_nil cookies[:session_id].presence
  end

  test "five wrong codes send the user back to the password step" do
    sign_in_with_password users(:one)
    5.times { post two_factor_challenge_path, params: { code: "000000" } }

    post two_factor_challenge_path, params: { code: current_code(users(:one)) }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id].presence
  end

  test "the pending step expires after five minutes" do
    sign_in_with_password users(:one)
    travel 6.minutes

    post two_factor_challenge_path, params: { code: current_code(users(:one)) }
    assert_redirected_to new_session_path
  end

  test "the challenge can't be reached without the password step" do
    get new_two_factor_challenge_path
    assert_redirected_to new_session_path

    post two_factor_challenge_path, params: { code: current_code(users(:one)) }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id].presence
  end

  test "a recovery code signs in once" do
    codes = users(:one).regenerate_recovery_codes!

    sign_in_with_password users(:one)
    post two_factor_challenge_path, params: { code: codes.first }
    assert_redirected_to root_url
    delete session_path

    sign_in_with_password users(:one)
    post two_factor_challenge_path, params: { code: codes.first }
    assert_redirected_to new_two_factor_challenge_path
  end

  test "guessing codes is rate limited per account" do
    10.times do |i|
      sign_in_with_password users(:one), env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
      post two_factor_challenge_path, params: { code: "000000" }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
    end

    sign_in_with_password users(:one), env: { "REMOTE_ADDR" => "198.51.100.1" }
    post two_factor_challenge_path, params: { code: current_code(users(:one)) }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_equal "Try again later.", flash[:alert]
    assert_nil cookies[:session_id].presence
  end

  test "a user without 2FA is sent to set it up and can't skip it" do
    sign_in_with_password users(:newcomer)
    assert_redirected_to new_two_factor_setup_path

    get root_path
    assert_redirected_to new_session_path
  end

  test "setup shows a QR code and the key, and enabling signs in and shows recovery codes once" do
    sign_in_with_password users(:newcomer)
    get new_two_factor_setup_path
    assert_response :success
    assert_select "img[alt='QR code for your authenticator app'][src^='data:image/svg+xml;base64,']"
    secret = css_select("#otp_secret").text.delete(" ")

    post two_factor_setup_path, params: { code: ROTP::TOTP.new(secret).now }
    assert_redirected_to recovery_codes_path
    assert cookies[:session_id].present?
    assert users(:newcomer).reload.two_factor_enabled?

    follow_redirect!
    assert_select "li.recovery-code", User::RECOVERY_CODE_COUNT

    get recovery_codes_path
    assert_select "li.recovery-code", 0
  end

  test "a wrong setup code doesn't enable 2FA" do
    sign_in_with_password users(:newcomer)
    get new_two_factor_setup_path

    post two_factor_setup_path, params: { code: "000000" }
    assert_redirected_to new_two_factor_setup_path
    assert_not users(:newcomer).reload.two_factor_enabled?
    assert_nil cookies[:session_id].presence
  end

  test "malformed setup and challenge codes are rejected without errors" do
    sign_in_with_password users(:newcomer)
    get new_two_factor_setup_path
    [ "6129849", "", [ "123456" ] ].each do |code|
      post two_factor_setup_path, params: { code: code }
      assert_redirected_to new_two_factor_setup_path
    end

    sign_in_with_password users(:one)
    [ "6129849", [ "123456" ], { "x" => "1" } ].each do |code|
      post two_factor_challenge_path, params: { code: code }
      assert_redirected_to new_two_factor_challenge_path
    end
  end

  test "a session from before 2FA was required is ended" do
    sign_in_as users(:newcomer)

    get entries_path
    assert_redirected_to new_session_path
    assert_not Session.exists?(user: users(:newcomer))
  end

  test "guessing codes is capped per account per day" do
    50.times do |i|
      travel 16.minutes if (i % 10).zero? && i.positive?
      sign_in_with_password users(:one), env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
      post two_factor_challenge_path, params: { code: "000000" }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
    end
    travel 16.minutes

    sign_in_with_password users(:one), env: { "REMOTE_ADDR" => "198.51.100.1" }
    post two_factor_challenge_path, params: { code: current_code(users(:one)) }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_equal "Try again later.", flash[:alert]
  end

  test "regenerating recovery codes is rate limited per account" do
    10.times do |i|
      sign_in_as users(:one)
      post recovery_codes_path, params: { code: "000000" }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
    end

    post recovery_codes_path, params: { code: current_code(users(:one)) }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_equal "Try again later.", flash[:alert]
  end

  test "regenerating recovery codes is capped per account per day" do
    sign_in_as users(:one)
    50.times do |i|
      travel 16.minutes if (i % 10).zero? && i.positive?
      post recovery_codes_path, params: { code: "000000" }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
    end
    travel 16.minutes

    post recovery_codes_path, params: { code: current_code(users(:one)) }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_equal "Try again later.", flash[:alert]
    assert_empty users(:one).recovery_codes

    sign_in_as users(:two)
    post recovery_codes_path, params: { code: current_code(users(:two)) }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_equal User::RECOVERY_CODE_COUNT, users(:two).recovery_codes.count
  end

  test "new recovery codes nobody opened aren't shown to the next user of the browser" do
    sign_in_as users(:one)
    post recovery_codes_path, params: { code: current_code(users(:one)) }
    delete session_path

    sign_in_as users(:two)
    assert_no_codes_shown
  end

  test "new recovery codes nobody opened aren't shown after the session expires" do
    sign_in_as users(:one)
    post recovery_codes_path, params: { code: current_code(users(:one)) }
    travel Session::IDLE_TIMEOUT + 1.day
    get root_path
    assert_redirected_to new_session_path

    sign_in_as users(:two)
    assert_no_codes_shown
  end

  test "the codes from a first setup nobody opened aren't shown to the next user of the browser" do
    sign_in_with_password users(:newcomer)
    get new_two_factor_setup_path
    post two_factor_setup_path, params: { code: ROTP::TOTP.new(css_select("#otp_secret").text.delete(" ")).now }
    assert_redirected_to recovery_codes_path
    delete session_path

    sign_in_as users(:one)
    assert_no_codes_shown
  end

  test "pages showing secrets aren't cached" do
    sign_in_with_password users(:newcomer)
    get new_two_factor_setup_path
    assert_equal "no-store", response.headers["Cache-Control"]

    sign_in_as users(:one)
    get recovery_codes_path
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
  end

  test "a sign in left halfway doesn't survive a password reset" do
    sign_in_with_password users(:one)
    put password_path, params: { token: users(:one).password_reset_token, password: "a-brand-new-passphrase", password_confirmation: "a-brand-new-passphrase" }

    post two_factor_challenge_path, params: { code: current_code(users(:one)) }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id].presence
  end

  test "a setup left halfway doesn't survive a password reset" do
    sign_in_with_password users(:newcomer)
    get new_two_factor_setup_path
    secret = css_select("#otp_secret").text.delete(" ")
    users(:newcomer).update!(password: "a-brand-new-passphrase")

    post two_factor_setup_path, params: { code: ROTP::TOTP.new(secret).now }
    assert_redirected_to new_session_path
    assert_not users(:newcomer).reload.two_factor_enabled?
  end

  test "setup can't replace an existing authenticator" do
    sign_in_with_password users(:one)
    secret = users(:one).otp_secret

    get new_two_factor_setup_path
    assert_redirected_to new_two_factor_challenge_path
    post two_factor_setup_path, params: { code: "123456" }
    assert_redirected_to new_two_factor_challenge_path
    assert_equal secret, users(:one).reload.otp_secret
  end

  test "signing up goes straight to 2FA setup" do
    post registration_path, params: { user: { email_address: "brand-new@example.com", password: "a-long-passphrase", password_confirmation: "a-long-passphrase" } }
    assert_redirected_to new_two_factor_setup_path
    assert_nil cookies[:session_id].presence
  end

  test "an emailed sign-in link still asks for the second factor" do
    post sign_in_link_path, params: { token: users(:one).generate_token_for(:email_sign_in) }
    assert_redirected_to new_two_factor_challenge_path
    assert_nil cookies[:session_id].presence

    post two_factor_challenge_path, params: { code: current_code(users(:one)) }
    assert cookies[:session_id].present?
  end

  test "regenerating recovery codes needs a current code" do
    sign_in_as users(:one)
    old = users(:one).regenerate_recovery_codes!

    post recovery_codes_path, params: { code: "000000" }
    assert_redirected_to recovery_codes_path
    assert users(:one).consume_recovery_code(old.first)

    post recovery_codes_path, params: { code: current_code(users(:one)) }
    follow_redirect!
    assert_select "li.recovery-code", User::RECOVERY_CODE_COUNT
    assert_not users(:one).consume_recovery_code(old.second)
  end

  private
    def sign_in_with_password(user, env: {})
      post session_path, params: { email_address: user.email_address, password: FIXTURE_PASSWORD }, env: env
    end

    def assert_no_codes_shown
      get recovery_codes_path
      assert_response :success
      assert_select "li.recovery-code", 0
    end

    def current_code(user)
      ROTP::TOTP.new(user.reload.otp_secret).now
    end
end
