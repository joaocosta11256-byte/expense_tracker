require "test_helper"

class UserTwoFactorTest < ActiveSupport::TestCase
  setup { @user = users(:newcomer) }

  test "the secret is encrypted at rest" do
    secret = User.generate_otp_secret
    @user.update!(otp_secret: secret)

    stored = User.connection.select_value("SELECT otp_secret FROM users WHERE id = #{@user.id}")
    assert_not_includes stored, secret
    assert_equal secret, @user.reload.otp_secret
  end

  test "enabling requires a valid code from the new secret and returns recovery codes" do
    secret = User.generate_otp_secret
    assert_nil @user.enable_two_factor!(secret, "000000")
    assert_not @user.reload.two_factor_enabled?

    codes = @user.enable_two_factor!(secret, ROTP::TOTP.new(secret).now)
    assert_equal User::RECOVERY_CODE_COUNT, codes.size
    assert @user.reload.two_factor_enabled?
    assert_equal User::RECOVERY_CODE_COUNT, @user.recovery_codes.count
  end

  test "enabling with a malformed code fails cleanly instead of raising" do
    secret = User.generate_otp_secret
    [ "6129849", "", nil, "abcdef", [ "123456" ], { "x" => "1" } ].each do |code|
      assert_nil @user.enable_two_factor!(secret, code), "#{code.inspect} should be rejected"
    end
    assert_not @user.reload.two_factor_enabled?
  end

  test "encryption keys aren't written in the app's config" do
    config = Dir[Rails.root.join("config/**/*.rb")].map { |path| File.read(path) }.join
    assert_no_match(/encryption\.(primary_key|deterministic_key|key_derivation_salt)\s*=\s*"/, config)
  end

  test "enabling can't overwrite an authenticator set up in the meantime" do
    first, second = User.find(@user.id), User.find(@user.id)
    secret_a, secret_b = User.generate_otp_secret, User.generate_otp_secret

    assert first.enable_two_factor!(secret_a, ROTP::TOTP.new(secret_a).now)
    assert_nil second.enable_two_factor!(secret_b, ROTP::TOTP.new(secret_b).now)
    assert_equal secret_a, @user.reload.otp_secret
  end

  test "enabling fails when the password was reset in the meantime" do
    stale = User.find(@user.id)
    @user.update!(password: "a-brand-new-passphrase")
    secret = User.generate_otp_secret

    assert_nil stale.enable_two_factor!(secret, ROTP::TOTP.new(secret).now)
    assert_not @user.reload.two_factor_enabled?
  end

  test "authentication codes are filtered from logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    assert_equal "[FILTERED]", filter.filter("code" => "abcde-fghij")["code"]
  end

  test "a code is accepted once and never replayed" do
    user = users(:one)
    code = ROTP::TOTP.new(user.otp_secret).now

    assert user.verify_otp(code)
    assert_not user.reload.verify_otp(code)
  end

  test "a code from the previous 30-second step is still accepted" do
    user = users(:one)
    code = ROTP::TOTP.new(user.otp_secret).at(30.seconds.ago)
    assert user.verify_otp(code)
  end

  test "wrong, blank or malformed codes are rejected" do
    user = users(:one)
    [ "000000", "", nil, "12345", "abcdef", [ "123456" ] ].each do |code|
      assert_not user.verify_otp(code), "#{code.inspect} should be rejected"
    end
  end

  test "codes are accepted with spaces" do
    user = users(:one)
    code = ROTP::TOTP.new(user.otp_secret).now
    assert user.verify_otp(code.insert(3, " "))
  end

  test "recovery codes work once each and are stored as digests" do
    codes = users(:one).regenerate_recovery_codes!
    assert_not RecoveryCode.exists?(code_digest: codes.first)

    assert users(:one).consume_recovery_code(codes.first.upcase)
    assert_not users(:one).consume_recovery_code(codes.first)
    assert users(:one).consume_recovery_code(codes.second)
  end

  test "regenerating recovery codes invalidates the old ones" do
    old = users(:one).regenerate_recovery_codes!
    users(:one).regenerate_recovery_codes!
    assert_not users(:one).consume_recovery_code(old.first)
  end

  test "recovery codes belong to their user" do
    codes = users(:one).regenerate_recovery_codes!
    assert_not users(:two).consume_recovery_code(codes.first)
  end

  test "replacing needs a valid code from the new secret" do
    user = users(:one)
    old, secret = user.otp_secret, User.generate_otp_secret

    assert_nil user.replace_two_factor!(secret, "000000", replacing: user.credentials_stamp)
    assert_equal old, user.reload.otp_secret

    assert_equal User::RECOVERY_CODE_COUNT, user.replace_two_factor!(secret, ROTP::TOTP.new(secret).now, replacing: user.credentials_stamp).size
    assert_equal secret, user.reload.otp_secret
  end

  test "only one of two replacements started from the same authenticator wins" do
    first, second = User.find(users(:one).id), User.find(users(:one).id)
    digest = first.credentials_stamp
    secret_a, secret_b = User.generate_otp_secret, User.generate_otp_secret

    assert first.replace_two_factor!(secret_a, ROTP::TOTP.new(secret_a).now, replacing: digest)
    assert_nil second.replace_two_factor!(secret_b, ROTP::TOTP.new(secret_b).now, replacing: digest)
    assert_equal secret_a, users(:one).reload.otp_secret
  end

  test "replacing can't turn two-factor on" do
    secret = User.generate_otp_secret
    assert_nil @user.replace_two_factor!(secret, ROTP::TOTP.new(secret).now, replacing: @user.credentials_stamp)
    assert_not @user.reload.two_factor_enabled?
  end
end
