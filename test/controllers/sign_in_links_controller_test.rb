require "test_helper"

class SignInLinksControllerTest < ActionDispatch::IntegrationTest
  setup { @user = users(:one) }

  test "too many failed attempts switch the account to email confirmation instead of blocking" do
    fail_sign_in_from_many_ips(@user, 10)

    assert_enqueued_email_with SignInLinkMailer, :sign_in_link, params: { user: @user } do
      post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    end
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id].presence
    assert_match "emailed a sign-in link", flash[:notice]
  end

  test "a wrong password in confirmation mode gets the same answer and sends nothing" do
    fail_sign_in_from_many_ips(@user, 10)

    # A job is queued either way so timing doesn't tell right from wrong, but nothing is sent
    assert_enqueued_jobs 1 do
      post session_path, params: { email_address: @user.email_address, password: "still-wrong" }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    end
    perform_enqueued_jobs
    assert_empty ActionMailer::Base.deliveries
    assert_redirected_to new_session_path
    assert_match "emailed a sign-in link", flash[:notice]
  end

  test "successful sign ins don't count towards the limit" do
    11.times do |i|
      post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
      complete_two_factor(@user, env: { "REMOTE_ADDR" => "203.0.113.#{i}" })
      delete session_path
    end

    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_redirected_to new_two_factor_challenge_path
  end

  test "other accounts keep signing in normally" do
    fail_sign_in_from_many_ips(@user, 10)

    post session_path, params: { email_address: users(:two).email_address, password: FIXTURE_PASSWORD }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_redirected_to new_two_factor_challenge_path
  end

  test "the link shows a confirmation page and only the button moves on to the second factor" do
    token = @user.generate_token_for(:email_sign_in)

    get sign_in_link_path(token: token)
    assert_response :success
    assert_nil cookies[:session_id].presence

    post sign_in_link_path, params: { token: token }
    assert_redirected_to new_two_factor_challenge_path
    complete_two_factor(@user)
    assert cookies[:session_id].present?
  end

  test "a link works only once" do
    token = @user.generate_token_for(:email_sign_in)
    post sign_in_link_path, params: { token: token }
    complete_two_factor(@user)
    delete session_path

    post sign_in_link_path, params: { token: token }
    assert_redirected_to new_session_path
    assert_match "invalid or has expired", flash[:alert]
  end

  test "a link expires after 15 minutes" do
    token = @user.generate_token_for(:email_sign_in)
    travel 16.minutes

    get sign_in_link_path(token: token)
    assert_redirected_to new_session_path
  end

  test "a bogus link is rejected" do
    post sign_in_link_path, params: { token: "not-a-token" }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id].presence
  end

  test "a link stops working after a password reset" do
    token = @user.generate_token_for(:email_sign_in)
    @user.update!(password: "a-brand-new-passphrase")

    post sign_in_link_path, params: { token: token }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id].presence
  end

  test "the link inside the email signs in" do
    fail_sign_in_from_many_ips(@user, 10)
    perform_enqueued_jobs do
      post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    end

    path = ActionMailer::Base.deliveries.last.text_part.body.to_s[%r{/sign_in_link\?token=\S+}]

    post path
    assert_redirected_to new_two_factor_challenge_path
    complete_two_factor(@user)
    assert cookies[:session_id].present?
  end

  test "an unknown account in confirmation mode gets the same answer" do
    fail_sign_in_from_many_ips(User.new(email_address: "ghost@example.com"), 10)

    perform_enqueued_jobs do
      post session_path, params: { email_address: "ghost@example.com", password: "whatever" }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    end
    assert_empty ActionMailer::Base.deliveries
    assert_match "emailed a sign-in link", flash[:notice]
  end

  test "direct sign in comes back once the window has passed" do
    fail_sign_in_from_many_ips(@user, 10)
    travel 16.minutes

    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    assert_redirected_to new_two_factor_challenge_path
  end

  test "guessing link tokens is rate limited" do
    10.times { post sign_in_link_path, params: { token: "guess-#{rand(10_000)}" } }

    post sign_in_link_path, params: { token: @user.generate_token_for(:email_sign_in) }
    assert_equal "Try again later.", flash[:alert]
    assert_nil cookies[:session_id].presence
  end

  test "using a link while signed in ends the previous session" do
    sign_in_as users(:two)
    previous = Current.session

    post sign_in_link_path, params: { token: @user.generate_token_for(:email_sign_in) }
    assert_redirected_to new_two_factor_challenge_path
    assert_not Session.exists?(previous.id)
  end

  private
    def fail_sign_in_from_many_ips(user, count)
      count.times do |i|
        post session_path, params: { email_address: user.email_address, password: "wrong" }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" }
      end
    end
end
