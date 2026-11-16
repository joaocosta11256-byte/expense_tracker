require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_session_path
    assert_response :success
  end

  test "create with valid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to root_path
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

    post session_path, params: { email_address: @user.email_address, password: "password" }
    assert_redirected_to entries_url
  end
end
