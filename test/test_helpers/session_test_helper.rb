module SessionTestHelper
  def sign_in_as(user)
    Current.session = user.sessions.create!

    ActionDispatch::TestRequest.create.cookie_jar.tap do |cookie_jar|
      cookie_jar.signed[:session_id] = Current.session.id
      cookies["session_id"] = cookie_jar[:session_id]
    end
  end

  # Finishes the second step after a password or sign-in-link step in integration tests.
  # Clears the replay guard so a test can sign in more than once within 30 seconds.
  def complete_two_factor(user, env: {})
    user.update_column(:otp_last_used_at, nil)
    post two_factor_challenge_path, params: { code: ROTP::TOTP.new(user.otp_secret).now }, env: env
  end

  def sign_out
    Current.session&.destroy!
    cookies.delete("session_id")
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include SessionTestHelper
end
