require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  test "connects with a valid session" do
    cookies.signed[:session_id] = users(:one).sessions.create!.id

    connect
    assert_equal users(:one), connection.current_user
  end

  test "rejects an expired session" do
    session = users(:one).sessions.create!
    session.update_columns(updated_at: 8.days.ago)
    cookies.signed[:session_id] = session.id

    assert_reject_connection { connect }
  end

  test "rejects a connection without a session" do
    assert_reject_connection { connect }
  end
end
