require "test_helper"

class EntryTest < ActiveSupport::TestCase
  test "to_csv generates header and one row per entry" do
    entry = entries(:groceries)
    csv = Entry.to_csv(Entry.where(id: entry.id))
    lines = csv.split("\n")

    assert_equal "date,description,category,kind,amount", lines.first
    assert_equal "#{entry.date.iso8601},Groceries,Food,expense,25.5", lines.second
    assert_equal 2, lines.size
  end

  test "to_csv respects the relation's ordering" do
    # Order by date descending: groceries (today) should come before paycheck (1 month ago)
    csv = Entry.to_csv(users(:one).entries.order(date: :desc))
    lines = csv.split("\n")

    assert_equal "date,description,category,kind,amount", lines.first
    # Second line should be groceries (most recent)
    assert_match "Groceries", lines[1]
    # Third line should be paycheck (older)
    assert_match "Paycheck", lines[2]
    assert_equal 3, lines.size
  end

  test "in_month filters entries to the given month" do
    month = Date.current.strftime("%Y-%m")
    assert_includes Entry.in_month(month), entries(:groceries)
    refute_includes Entry.in_month(month), entries(:paycheck)
  end

  test "in_month returns all entries for blank or invalid param" do
    assert_equal Entry.count, Entry.in_month(nil).count
    assert_equal Entry.count, Entry.in_month("").count
    assert_equal Entry.count, Entry.in_month("not-a-month").count
  end

  test "amount must be positive and fit a sensible maximum" do
    entry = entries(:groceries)

    [ "0", "-1", "100000000", "1e400" ].each do |amount|
      entry.amount = amount
      assert_not entry.valid?, "#{amount} should be rejected"
    end

    entry.amount = "99999999.99"
    assert entry.valid?
  end
end
