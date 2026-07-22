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
end
