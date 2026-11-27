require "test_helper"

class SessionTest < ActiveSupport::TestCase
  setup { @session = users(:one).sessions.create! }

  test "expires after a week without activity" do
    travel 6.days
    assert_not @session.expired?

    travel 2.days
    assert @session.expired?
  end

  test "expires 30 days after sign in even when active" do
    travel 29.days
    @session.touch
    assert_not @session.expired?

    travel 2.days
    @session.touch
    assert @session.expired?
  end

  test "expired scope matches expired? for idle and old sessions" do
    fresh = users(:one).sessions.create!
    travel 8.days
    still_fresh = users(:one).sessions.create!

    assert_equal [ @session, fresh ].sort, Session.expired.sort
    assert_not_includes Session.expired, still_fresh
  end
end
