require "test_helper"

class TokenLoggingTest < ActionDispatch::IntegrationTest
  setup { @user = users(:one) }

  %w[ info debug ].each do |level|
    test "reset tokens stay out of the log at #{level} level" do
      token = @user.password_reset_token
      log = capture_log(level) do
        get edit_password_path(token: token)
        assert_response :success
        # A refused password redirects back to a URL with the token
        put password_path, params: { token: token, password: "short", password_confirmation: "short" }
        assert_redirected_to edit_password_path(token: token)
        put password_path, params: { token: token, password: "a-brand-new-passphrase", password_confirmation: "a-brand-new-passphrase" }
        assert_redirected_to new_session_path
      end

      assert_match 'Started GET "/password/edit?token=[FILTERED]"', log
      assert_match %r{Redirected to http://www.example.com/password/edit\?token=\[FILTERED\]}, log
      assert_match(/Parameters: \{.*"token" ?=> ?"\[FILTERED\]"/, log)
      assert_not_includes log, token
    end

    test "sign-in link tokens stay out of the log at #{level} level" do
      token = @user.generate_token_for(:email_sign_in)
      log = capture_log(level) do
        get sign_in_link_path(token: token)
        assert_response :success
        post sign_in_link_path, params: { token: token }
        assert_redirected_to new_two_factor_challenge_path
      end

      assert_match 'Started GET "/sign_in_link?token=[FILTERED]"', log
      assert_match 'Started POST "/sign_in_link"', log
      assert_not_includes log, token
    end

    test "the emails that carry a token stay out of the log at #{level} level" do
      log = capture_log(level) do
        perform_enqueued_jobs do
          PasswordsMailer.reset(@user).deliver_later
          SignInLinkMailer.with(user: @user).sign_in_link.deliver_later
        end
      end

      assert_match(/Performed ActionMailer::MailDeliveryJob/, log)
      tokens = ActionMailer::Base.deliveries.map { |mail| mail.text_part.body.to_s[/token=(\S+)/, 1] }
      assert_equal 2, tokens.compact.size
      tokens.each { |token| assert_not_includes log.delete("=\r\n"), token.delete("=") }
    end
  end

  test "the emails link to the pages with the token as a parameter" do
    PasswordsMailer.reset(@user).deliver_now
    SignInLinkMailer.with(user: @user).sign_in_link.deliver_now
    reset, sign_in = ActionMailer::Base.deliveries.last(2)

    [ reset.text_part, reset.html_part ].each do |part|
      get part.decoded[%r{http://example\.com/password/edit\?token=[^\s"]+}]
      assert_response :success
    end
    [ sign_in.text_part, sign_in.html_part ].each do |part|
      get part.decoded[%r{http://example\.com/sign_in_link\?token=[^\s"]+}]
      assert_response :success
    end
  end

  test "the forms send the token in the body" do
    reset, sign_in = @user.password_reset_token, @user.generate_token_for(:email_sign_in)

    get edit_password_path(token: reset)
    assert_select "form[action='/password'] input[type=hidden][name=token][value=?]", reset
    get sign_in_link_path(token: sign_in)
    assert_select "form[action='/sign_in_link'] input[type=hidden][name=token][value=?]", sign_in
  end

  test "the old addresses with the token in the path are gone" do
    reset, sign_in = @user.password_reset_token, @user.generate_token_for(:email_sign_in)

    [ "/passwords/#{reset}/edit", "/sign_in_links/#{sign_in}" ].each do |path|
      get path
      assert_response :not_found
    end
    put "/passwords/#{reset}", params: { password: "a-brand-new-passphrase", password_confirmation: "a-brand-new-passphrase" }
    assert_response :not_found
    post "/sign_in_links/#{sign_in}"
    assert_response :not_found
  end

  test "links work for 14 minutes and not for 16" do
    reset, sign_in = @user.password_reset_token, @user.generate_token_for(:email_sign_in)

    travel 14.minutes
    get edit_password_path(token: reset)
    assert_response :success
    get sign_in_link_path(token: sign_in)
    assert_response :success

    travel 2.minutes
    get edit_password_path(token: reset)
    assert_redirected_to new_password_path
    get sign_in_link_path(token: sign_in)
    assert_redirected_to new_session_path
  end

  test "missing or malformed tokens are invalid links, not errors" do
    reset, sign_in = @user.password_reset_token, @user.generate_token_for(:email_sign_in)

    [ {}, { token: "" }, { token: [ reset ] }, { token: { a: reset } } ].each do |params|
      get edit_password_path, params: params
      assert_redirected_to new_password_path
      put password_path, params: params.merge(password: "a-brand-new-passphrase", password_confirmation: "a-brand-new-passphrase")
      assert_redirected_to new_password_path
    end
    [ {}, { token: "" }, { token: [ sign_in ] }, { token: { a: sign_in } } ].each do |params|
      get sign_in_link_path, params: params
      assert_redirected_to new_session_path
      post sign_in_link_path, params: params
      assert_redirected_to new_session_path
    end
  end

  private
    def capture_log(level)
      output = StringIO.new
      logger = ActiveSupport::Logger.new(output, level: level)
      Rails.logger.broadcast_to(logger)
      yield
      output.string
    ensure
      Rails.logger.stop_broadcasting_to(logger)
    end
end
