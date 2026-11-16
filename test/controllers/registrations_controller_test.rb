require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "new" do
    get new_registration_path
    assert_response :success
  end

  test "create signs the new user in" do
    assert_difference("User.count") do
      post registration_path, params: { user: { email_address: "new@example.com", password: "password123", password_confirmation: "password123" } }
    end

    assert_redirected_to root_path
    assert cookies[:session_id].present?
  end

  test "create with invalid data re-renders the form" do
    assert_no_difference("User.count") do
      post registration_path, params: { user: { email_address: "one@example.com", password: "short", password_confirmation: "other" } }
    end

    assert_response :unprocessable_content
    assert_nil cookies[:session_id]
  end

  test "signed-in users are sent to the dashboard" do
    sign_in_as users(:one)
    get new_registration_path
    assert_redirected_to root_path
  end
end
