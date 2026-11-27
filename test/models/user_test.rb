require "test_helper"

class UserTest < ActiveSupport::TestCase
  STRONG = "correct-horse-battery".freeze

  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "requires a valid, unique email address" do
    assert_not User.new(email_address: "", password: STRONG).valid?
    assert_not User.new(email_address: "not-an-email", password: STRONG).valid?
    assert_not User.new(email_address: "ONE@example.com", password: STRONG).valid?
    assert User.new(email_address: "new@example.com", password: STRONG).valid?
  end

  test "requires a password of at least 12 characters" do
    assert_password_rejected "elevenchars", "is too short (minimum is 12 characters)"
    assert User.new(email_address: "new@example.com", password: "twelve-chars").valid?
  end

  test "rejects common passwords and common words padded with digits or symbols" do
    [ "password1234", "Password123456", "qwerty123456!!", "!!iloveyou2026" ].each do |password|
      assert_password_rejected password, "is too common"
    end
  end

  test "rejects predictable patterns that the list alone misses" do
    [ "123456789012", "aaaaaaaaaaaa", "abababababab", "passwordpassword", "p@ssw0rd1234", "Qwerty!!2026" ].each do |password|
      assert_password_rejected password, "is too common"
    end
  end

  test "whitespace padding doesn't count towards the length" do
    assert_password_rejected "   short-one   ", "is too short"
    assert_password_rejected " " * 14, "is too short"
  end

  test "rejects passwords containing the email's name" do
    user = User.new(email_address: "joaquim@example.com", password: "my-joaquim-secret")
    assert_not user.valid?
    assert_includes user.errors[:password], "must not contain your email address"
  end

  test "very short email names are not treated as part of the password" do
    assert User.new(email_address: "jo@example.com", password: "journey-to-the-hills").valid?
  end

  test "rules only apply when the password changes" do
    assert users(:one).valid?
  end

  test "entries are reached through the user's categories" do
    assert_equal [ entries(:groceries), entries(:paycheck) ].sort, users(:one).entries.sort
    assert_equal [ entries(:landlord) ], users(:two).entries.to_a
  end

  test "destroying a user removes their categories and entries" do
    user = users(:two)
    assert_difference [ "Category.count", "Entry.count" ], -1 do
      user.destroy
    end
  end

  private
    def assert_password_rejected(password, message)
      user = User.new(email_address: "new@example.com", password: password)
      assert_not user.valid?, "#{password.inspect} should be rejected"
      assert_includes user.errors[:password].join, message
    end
end
