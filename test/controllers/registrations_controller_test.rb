require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "new" do
    get new_registration_path
    assert_response :success
  end

  test "create sends the new user to two-factor setup" do
    assert_difference("User.count") do
      post registration_path, params: { user: { email_address: "new@example.com", password: "a-long-passphrase", password_confirmation: "a-long-passphrase" } }
    end

    assert_redirected_to new_two_factor_setup_path
    assert_nil cookies[:session_id].presence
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

  test "too many sign ups from one IP are rate limited" do
    10.times { |i| post registration_path, params: { user: { email_address: "spam#{i}@example.com", password: "x", password_confirmation: "x" } } }

    assert_no_difference("User.count") do
      post registration_path, params: { user: { email_address: "real@example.com", password: "a-long-passphrase", password_confirmation: "a-long-passphrase" } }
    end
    assert_equal "Try again later.", flash[:alert]
  end

  test "a whitespace-only password is rejected" do
    assert_no_difference("User.count") do
      post registration_path, params: { user: { email_address: "blank@example.com", password: " " * 14, password_confirmation: " " * 14 } }
    end
    assert_response :unprocessable_content
  end
end
