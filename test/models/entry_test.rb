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
    csv = Entry.to_csv(Entry.order(date: :desc))
    lines = csv.split("\n")

    assert_equal "date,description,category,kind,amount", lines.first
    # Second line should be groceries (most recent)
    assert_match "Groceries", lines[1]
    # Third line should be paycheck (older)
    assert_match "Paycheck", lines[2]
    assert_equal 3, lines.size
  end
end
