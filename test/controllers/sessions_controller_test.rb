require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_session_path
    assert_response :success
  end

  test "create with valid credentials" do
    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    assert_redirected_to new_two_factor_challenge_path

    complete_two_factor(@user)
    assert_redirected_to root_url
    assert cookies[:session_id]
  end

  test "create with invalid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "wrong" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "destroy" do
    sign_in_as(User.take)

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end

  test "signed-in users are sent to the dashboard" do
    sign_in_as(User.take)
    get new_session_path
    assert_redirected_to root_path
  end

  test "create without a password is a bad request" do
    post session_path, params: { email_address: @user.email_address }
    assert_response :bad_request
  end

  test "destroy removes the session record" do
    sign_in_as(@user)
    assert_difference("Session.count", -1) { delete session_path }
  end

  test "returns to the requested page after signing in" do
    get entries_path
    assert_redirected_to new_session_path

    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    complete_two_factor(@user)
    assert_redirected_to entries_url
  end

  test "a form sent without a session doesn't become the page to return to" do
    post quick_entry_path
    assert_redirected_to new_session_path

    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    complete_two_factor(@user)
    assert_redirected_to root_url
  end

  test "too many attempts from one IP are rate limited" do
    10.times { post session_path, params: { email_address: "nobody-#{rand(1000)}@example.com", password: "wrong" } }

    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    assert_redirected_to new_session_path
    assert_equal "Try again later.", flash[:alert]
    assert_nil cookies[:session_id].presence
  end

  test "an array email address is rejected instead of dodging the per-account limit" do
    post session_path, params: { email_address: [ users(:one).email_address, "x@nowhere.test" ], password: FIXTURE_PASSWORD }
    assert_response :bad_request
    assert_nil cookies[:session_id].presence
  end

  test "a hash email address is a bad request" do
    post session_path, params: { email_address: { x: "1" }, password: FIXTURE_PASSWORD }
    assert_response :bad_request
  end

  test "signing in and out rotates the CSP nonce" do
    get new_session_path
    before = csp_nonce

    post session_path, params: { email_address: users(:one).email_address, password: FIXTURE_PASSWORD }
    complete_two_factor(users(:one))
    get root_path
    signed_in = csp_nonce
    assert_not_equal before, signed_in

    delete session_path
    get new_session_path
    assert_not_equal signed_in, csp_nonce
  end

  private
    def csp_nonce
      response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
    end
end
