require "test_helper"

class TwoFactor::ReplacementsControllerTest < ActionDispatch::IntegrationTest
  RAILS_SESSION = "_expense_tracker_session"

  setup do
    @user = users(:one)
    @old_secret = @user.otp_secret
    sign_in_as @user
  end

  test "the Security page links to the replacement" do
    get recovery_codes_path
    assert_select "a[href=?]", new_two_factor_replacement_path
  end

  test "every step needs a session" do
    sign_out

    get new_two_factor_replacement_path
    assert_redirected_to new_session_path
    confirm_identity
    assert_redirected_to new_session_path
    get edit_two_factor_replacement_path
    assert_redirected_to new_session_path
    confirm_new_app "123456"
    assert_redirected_to new_session_path
  end

  test "the password and a code from the old app allow scanning a new one" do
    get new_two_factor_replacement_path
    assert_response :success

    confirm_identity
    assert_redirected_to edit_two_factor_replacement_path
    follow_redirect!

    assert_select "img[alt='QR code for your authenticator app'][src^='data:image/svg+xml;base64,']"
    assert_not_equal @old_secret, shown_secret
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
  end

  test "the old app works until a code from the new one is accepted" do
    old_codes = @user.regenerate_recovery_codes!
    secret = start_replacement
    assert_equal @old_secret, @user.reload.otp_secret

    confirm_new_app code_for(secret)
    assert_redirected_to recovery_codes_path
    assert_equal secret, @user.reload.otp_secret
    assert_not @user.consume_recovery_code(old_codes.first)

    follow_redirect!
    new_codes = css_select("li.recovery-code").map(&:text)
    assert_equal User::RECOVERY_CODE_COUNT, new_codes.size
    assert @user.consume_recovery_code(new_codes.first)
  end

  test "the code that confirmed the new app can't be used again to sign in" do
    secret = start_replacement
    code = code_for(secret)
    confirm_new_app code

    assert_not @user.reload.verify_otp(code)
  end

  test "a recovery code works in place of the old app, once" do
    code = @user.regenerate_recovery_codes!.first
    confirm_identity code: code
    assert_redirected_to edit_two_factor_replacement_path

    confirm_identity code: code
    assert_redirected_to new_two_factor_replacement_path
  end

  test "the recovery code used to sign in doesn't count for the replacement" do
    first, second = @user.regenerate_recovery_codes!
    sign_out
    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    post two_factor_challenge_path, params: { code: first }

    confirm_identity code: first
    assert_redirected_to new_two_factor_replacement_path
    confirm_identity code: second
    assert_redirected_to edit_two_factor_replacement_path
  end

  test "a wrong password is refused and doesn't use up the code" do
    code = @user.regenerate_recovery_codes!.first
    confirm_identity password: "not-the-password", code: code

    assert_redirected_to new_two_factor_replacement_path
    get edit_two_factor_replacement_path
    assert_redirected_to new_two_factor_replacement_path
    assert @user.consume_recovery_code(code)
  end

  test "a wrong password and a wrong code get the same message" do
    confirm_identity password: "not-the-password"
    wrong_password = flash[:alert]
    confirm_identity code: "000000"

    assert_equal wrong_password, flash[:alert]
    assert_redirected_to new_two_factor_replacement_path
    get edit_two_factor_replacement_path
    assert_redirected_to new_two_factor_replacement_path
  end

  test "a code from the old app can't be used twice" do
    @user.update_column(:otp_last_used_at, nil)
    code = code_for(@old_secret)
    assert @user.verify_otp(code)

    confirm_identity code: code
    assert_redirected_to new_two_factor_replacement_path
  end

  test "malformed passwords and codes are refused without errors" do
    [ { password: [ FIXTURE_PASSWORD ], code: "123456" }, { password: FIXTURE_PASSWORD, code: { x: "1" } }, {} ].each do |params|
      post two_factor_replacement_path, params: params
      assert_response :bad_request
    end

    start_replacement
    [ "6129849", "", nil, [ "123456" ], { x: "1" } ].each do |code|
      confirm_new_app code
      assert_redirected_to edit_two_factor_replacement_path
    end
    assert_equal @old_secret, @user.reload.otp_secret
  end

  test "a wrong code from the new app keeps the old one and the same key" do
    secret = start_replacement
    confirm_new_app "000000"

    assert_redirected_to edit_two_factor_replacement_path
    follow_redirect!
    assert_equal secret, shown_secret
    assert_equal @old_secret, @user.reload.otp_secret
  end

  test "a code from the old app doesn't confirm the new one" do
    start_replacement
    confirm_new_app code_for(@old_secret)
    assert_equal @old_secret, @user.reload.otp_secret
  end

  test "a started replacement expires after ten minutes" do
    secret = start_replacement
    travel 9.minutes
    get edit_two_factor_replacement_path
    assert_response :success

    travel 2.minutes
    get edit_two_factor_replacement_path
    assert_redirected_to new_two_factor_replacement_path
    confirm_new_app code_for(secret)
    assert_redirected_to new_two_factor_replacement_path
    assert_equal @old_secret, @user.reload.otp_secret
  end

  test "a started replacement doesn't carry over to another session of the same user" do
    secret = start_replacement
    sign_in_as @user

    get edit_two_factor_replacement_path
    assert_redirected_to new_two_factor_replacement_path
    confirm_new_app code_for(secret)
    assert_equal @old_secret, @user.reload.otp_secret
  end

  test "a started replacement doesn't carry over to the next user of the browser" do
    secret = start_replacement
    delete session_path
    sign_in_as users(:two)
    secret_of_two = users(:two).otp_secret

    confirm_new_app code_for(secret)
    assert_redirected_to new_two_factor_replacement_path
    assert_equal secret_of_two, users(:two).reload.otp_secret
  end

  test "a cookie from before a finished replacement can't bring its key back" do
    first_secret = start_replacement
    replayed = cookies[RAILS_SESSION]
    session_record = @user.sessions.sole

    @user.update!(otp_secret: User.generate_otp_secret)
    current_secret = @user.otp_secret
    cookies[RAILS_SESSION] = replayed
    assert Session.exists?(session_record.id)

    get edit_two_factor_replacement_path
    assert_redirected_to new_two_factor_replacement_path
    confirm_new_app code_for(first_secret)
    assert_equal current_secret, @user.reload.otp_secret
  end

  test "a copied session cookie stops working before the new key is shown" do
    copied = cookies["session_id"]
    start_replacement

    browser = open_session
    browser.cookies["session_id"] = copied
    browser.get edit_two_factor_replacement_path
    browser.assert_redirected_to new_session_path
  end

  test "finishing ends every session and gives this browser a new one" do
    other_browser = @user.sessions.create!
    secret = start_replacement
    before = @user.sessions.pluck(:id)
    assert_includes before, other_browser.id

    confirm_new_app code_for(secret)
    assert_equal 1, @user.sessions.count
    assert_empty before & @user.sessions.pluck(:id)
    get root_path
    assert_response :success
  end

  test "other users keep their sessions" do
    theirs = users(:two).sessions.create!
    confirm_new_app code_for(start_replacement)
    assert Session.exists?(theirs.id)
  end

  test "the owner is told by email, without any secret" do
    secret = start_replacement
    assert_no_enqueued_emails { confirm_new_app "000000" }

    perform_enqueued_jobs { confirm_new_app code_for(secret) }
    mail = ActionMailer::Base.deliveries.sole
    assert_equal [ @user.email_address ], mail.to
    assert_equal "Your authenticator app was replaced", mail.subject
    [ mail.text_part, mail.html_part ].each do |part|
      assert_match new_password_url(host: "example.com"), part.body.to_s
      assert_no_match(/#{secret}|#{@old_secret}/, part.body.to_s)
    end
  end

  test "attempts are limited per IP" do
    10.times { confirm_identity code: "000000" }
    @user.update_column(:otp_last_used_at, nil)
    Rails.cache.delete_matched(/per-account/)

    confirm_identity
    assert_limited
  end

  test "attempts are limited per account across IPs" do
    10.times { |i| confirm_identity code: "000000", ip: "203.0.113.#{i}" }

    confirm_identity ip: "198.51.100.1"
    assert_limited
  end

  test "attempts are limited per account per day" do
    50.times do |i|
      travel 16.minutes if (i % 10).zero? && i.positive?
      confirm_identity code: "000000", ip: "203.0.113.#{i}"
    end
    travel 16.minutes

    confirm_identity ip: "198.51.100.1"
    assert_limited
  end

  test "wrong codes from the new app count towards the limit" do
    secret = start_replacement
    9.times { |i| patch two_factor_replacement_path, params: { code: "000000" }, env: { "REMOTE_ADDR" => "203.0.113.#{i}" } }

    patch two_factor_replacement_path, params: { code: code_for(secret) }, env: { "REMOTE_ADDR" => "198.51.100.1" }
    assert_equal "Try again later.", flash[:alert]
    assert_equal @old_secret, @user.reload.otp_secret
  end

  test "a password reset while the identity is being confirmed wins" do
    after_calling(:verify_otp, -> { reset_password }) { confirm_identity }

    assert_redirected_to new_session_path
    assert_empty @user.sessions.reload
  end

  test "a password reset while the new app is being confirmed wins" do
    secret = start_replacement
    after_calling(:normalize_otp, -> { reset_password }) { confirm_new_app code_for(secret) }

    assert_equal @old_secret, @user.reload.otp_secret
    assert_empty @user.sessions
  end

  test "a password reset right after the new app is saved still ends the session" do
    secret = start_replacement
    assert_enqueued_emails 1 do
      after_calling(:replace_two_factor!, -> { reset_password }) { confirm_new_app code_for(secret) }
    end

    assert_redirected_to new_session_path
    assert_empty @user.sessions.reload
  end

  test "a sign in with the old app that overlaps the replacement doesn't get a session" do
    sign_out
    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    replace = -> { User.find(@user.id).update!(otp_secret: User.generate_otp_secret) }
    after_calling(:verify_otp, replace) { post two_factor_challenge_path, params: { code: code_for(@old_secret) } }

    assert_redirected_to new_session_path
    assert_empty @user.sessions.reload
  end

  test "new recovery codes asked for with the old app don't replace the ones from a replacement that overlaps" do
    codes = nil
    replace = -> { codes = replace_authenticator }
    after_calling(:verify_otp, replace) { post recovery_codes_path, params: { code: code_for(@old_secret) } }

    assert_equal User::RECOVERY_CODE_COUNT, codes.size
    assert @user.consume_recovery_code(codes.first)
  end

  test "new recovery codes can't be made with a user loaded before the replacement" do
    stale = User.find(@user.id)
    codes = replace_authenticator
    @user.update_column(:otp_last_used_at, nil)

    assert_nil stale.renew_recovery_codes!(code_for(@old_secret))
    assert @user.consume_recovery_code(codes.first)
  end

  test "the codes from a replacement nobody opened aren't shown to the next user of the browser" do
    confirm_new_app code_for(start_replacement)
    assert_redirected_to recovery_codes_path
    delete session_path

    sign_in_as users(:two)
    get recovery_codes_path
    assert_response :success
    assert_select "li.recovery-code", 0
  end

  test "the limits don't touch signing in" do
    10.times { |i| confirm_identity code: "000000", ip: "203.0.113.#{i}" }
    sign_out

    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    complete_two_factor @user
    assert_redirected_to root_url
  end

  test "signing in with a recovery code says how many are left and links to the replacement" do
    codes = @user.regenerate_recovery_codes!
    sign_out
    get entries_path
    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    post two_factor_challenge_path, params: { code: codes.first }
    follow_redirect!

    assert_select "#recovery_codes_left", /9 recovery codes left/
    assert_select "#recovery_codes_left a[href=?]", new_two_factor_replacement_path
    get entries_path
    assert_select "#recovery_codes_left", 0
  end

  test "signing in with the last recovery code offers new codes instead, because a replacement needs another one" do
    code = @user.regenerate_recovery_codes!.last
    @user.recovery_codes.where.not(code_digest: RecoveryCode.digest(code)).delete_all
    sign_out
    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    post two_factor_challenge_path, params: { code: code }
    follow_redirect!

    assert_select "#recovery_codes_left", /last recovery code/
    assert_select "#recovery_codes_left a[href=?]", recovery_codes_path
    assert_select "#recovery_codes_left a[href=?]", new_two_factor_replacement_path, count: 0
  end

  test "signing in with the app doesn't mention recovery codes" do
    sign_out
    post session_path, params: { email_address: @user.email_address, password: FIXTURE_PASSWORD }
    complete_two_factor @user
    follow_redirect!
    assert_select "#recovery_codes_left", 0
  end

  private
    def confirm_identity(password: FIXTURE_PASSWORD, code: code_for(@old_secret), ip: "127.0.0.1")
      post two_factor_replacement_path, params: { password: password, code: code }, env: { "REMOTE_ADDR" => ip }
    end

    def confirm_new_app(code)
      patch two_factor_replacement_path, params: { code: code }
    end

    def start_replacement
      confirm_identity
      follow_redirect!
      shown_secret
    end

    # The whole replacement, as another request would finish it
    def replace_authenticator
      user = User.find(@user.id)
      secret = User.generate_otp_secret
      user.replace_two_factor!(secret, code_for(secret), replacing: user.credentials_stamp)
    end

    def reset_password
      user = User.find(@user.id)
      user.update!(password: "a-brand-new-passphrase")
      user.sessions.destroy_all
    end

    # Runs something else right after a method of User returns, as a request on another thread could
    def after_calling(name, action)
      original = User.instance_method(name)
      User.define_method(name) { |*args, **options| original.bind_call(self, *args, **options).tap { action.call } }
      yield
    ensure
      User.remove_method(name)
    end

    def shown_secret = css_select("#otp_secret").text.delete(" ")

    def code_for(secret) = ROTP::TOTP.new(secret).now

    def assert_limited
      assert_equal "Try again later.", flash[:alert]
      get edit_two_factor_replacement_path
      assert_redirected_to new_two_factor_replacement_path
    end
end
