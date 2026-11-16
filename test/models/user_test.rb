require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "requires a valid, unique email address" do
    assert_not User.new(email_address: "", password: "password").valid?
    assert_not User.new(email_address: "not-an-email", password: "password").valid?
    assert_not User.new(email_address: "ONE@example.com", password: "password").valid?
    assert User.new(email_address: "new@example.com", password: "password").valid?
  end

  test "requires a password of at least 8 characters" do
    assert_not User.new(email_address: "new@example.com", password: "short").valid?
    assert User.new(email_address: "new@example.com", password: "longenough").valid?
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
end
