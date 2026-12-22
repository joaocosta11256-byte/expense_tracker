require "test_helper"

class SessionExpiryTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "an idle session is signed out and removed" do
    travel 8.days

    assert_difference("Session.count", -1) { get root_url }
    assert_redirected_to new_session_url
  end

  test "regular activity keeps the session alive within the absolute limit" do
    travel 6.days
    get root_url
    assert_response :success

    travel 6.days
    get root_url
    assert_response :success
  end

  test "a session ends after 30 days even with regular activity" do
    # Stops short of day 30: travel drops the milliseconds, so landing on the limit itself could go either way
    5.times do
      travel 5.days
      get root_url
      assert_response :success
    end

    travel 6.days
    get root_url
    assert_redirected_to new_session_url
  end

  test "signing in clears the user's expired sessions" do
    stale = users(:one).sessions.create!
    stale.update_columns(updated_at: 8.days.ago)

    post session_path, params: { email_address: users(:one).email_address, password: FIXTURE_PASSWORD }
    complete_two_factor(users(:one))
    assert_not Session.exists?(stale.id)
  end

  test "the session cookie expires with the absolute limit instead of being permanent" do
    sign_out
    post session_path, params: { email_address: users(:one).email_address, password: FIXTURE_PASSWORD }
    complete_two_factor(users(:one))

    cookie = response.headers["Set-Cookie"].then { |c| Array(c).join("\n") }[/session_id=[^\n]*/]
    expires = Time.httpdate(cookie[/expires=([^;]+)/i, 1])
    assert_in_delta 30.days.from_now, expires, 1.minute
    assert_match(/httponly/i, cookie)
    assert_match(/samesite=lax/i, cookie)
  end
end
