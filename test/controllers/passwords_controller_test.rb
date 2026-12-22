require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_password_path
    assert_response :success
  end

  test "create" do
    post passwords_path, params: { email_address: @user.email_address }
    assert_enqueued_email_with PasswordsMailer, :reset, args: [ @user ]
    assert_redirected_to new_session_path

    follow_redirect!
    assert_notice "reset instructions sent"
  end

  test "create for an unknown user redirects but sends no mail" do
    post passwords_path, params: { email_address: "missing-user@example.com" }
    assert_enqueued_emails 0
    assert_redirected_to new_session_path

    follow_redirect!
    assert_notice "reset instructions sent"
  end

  test "edit" do
    get edit_password_path(token: @user.password_reset_token)
    assert_response :success
  end

  test "edit with invalid password reset token" do
    get edit_password_path(token: "invalid token")
    assert_redirected_to new_password_path

    follow_redirect!
    assert_notice "reset link is invalid"
  end

  test "update" do
    assert_changes -> { @user.reload.password_digest } do
      put password_path, params: { token: @user.password_reset_token, password: "new-password", password_confirmation: "new-password" }
      assert_redirected_to new_session_path
    end

    follow_redirect!
    assert_notice "Password has been reset"
  end

  test "update with non matching passwords" do
    token = @user.password_reset_token
    assert_no_changes -> { @user.reload.password_digest } do
      put password_path, params: { token: token, password: "no", password_confirmation: "match" }
      assert_redirected_to edit_password_path(token: token)
    end

    follow_redirect!
    assert_notice "Password confirmation doesn't match"
  end

  test "update with a too short password" do
    token = @user.password_reset_token
    assert_no_changes -> { @user.reload.password_digest } do
      put password_path, params: { token: token, password: "short", password_confirmation: "short" }
      assert_redirected_to edit_password_path(token: token)
    end

    follow_redirect!
    assert_notice "too short"
  end


  test "update with a blank password changes nothing" do
    @user.sessions.create!
    token = @user.password_reset_token

    put password_path, params: { token: token, password: "", password_confirmation: "" }
    assert_redirected_to edit_password_path(token: token)
    assert_not_empty @user.sessions.reload

    follow_redirect!
    assert_notice "Password can't be blank"
  end

  test "update signs out every session and the link only works once" do
    @user.sessions.create!
    token = @user.password_reset_token

    put password_path, params: { token: token, password: "new-password", password_confirmation: "new-password" }
    assert_empty @user.sessions.reload

    get edit_password_path(token: token)
    assert_redirected_to new_password_path
  end

  test "the password doesn't change if the sessions can't be ended" do
    @user.sessions.create!
    token = @user.password_reset_token
    params = { token: token, password: "a-brand-new-passphrase", password_confirmation: "a-brand-new-passphrase" }

    failing_to_end_sessions do
      assert_raises(ActiveRecord::StatementInvalid) { put password_path, params: params }
    end
    assert User.find(@user.id).authenticate(FIXTURE_PASSWORD)

    put password_path, params: params
    assert_redirected_to new_session_path
    assert_empty @user.sessions.reload
  end

  test "reset emails for one account are rate limited across IPs" do
    5.times do |i|
      post passwords_path, params: { email_address: @user.email_address }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
    end

    assert_no_enqueued_emails do
      post passwords_path, params: { email_address: @user.email_address }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    end
    assert_equal "Try again later.", flash[:alert]
  end

  test "an array email address is rejected and sends no mail" do
    assert_no_enqueued_emails do
      post passwords_path, params: { email_address: [ @user.email_address, "x@nowhere.test" ] }
    end
    assert_response :bad_request
  end

  test "update applies the full password policy" do
    token = @user.password_reset_token
    put password_path, params: { token: token, password: "password12345", password_confirmation: "password12345" }
    assert_redirected_to edit_password_path(token: token)

    follow_redirect!
    assert_notice "too common"
  end


  private
    def failing_to_end_sessions
      Session.define_method(:destroy) { raise ActiveRecord::StatementInvalid, "database is locked" }
      yield
    ensure
      Session.remove_method(:destroy)
    end

    def assert_notice(text)
      assert_select "div", /#{text}/
    end
end
