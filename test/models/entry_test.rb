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

  FORMULA_STARTS = [ "=1+1", "+1", "-1", "@SUM(A1)", "\t=1", "\r=1" ].freeze

  def csv_rows(relation)
    CSV.parse(Entry.to_csv(relation), headers: true)
  end

  test "to_csv neutralises formulas in the description" do
    entry = entries(:groceries)
    FORMULA_STARTS.each do |text|
      entry.update_columns(description: text)
      cell = csv_rows(Entry.where(id: entry.id)).first["description"]
      assert_equal "'#{text}", cell
    end
  end

  test "to_csv neutralises formulas in the category name" do
    entry = entries(:groceries)
    FORMULA_STARTS.each do |text|
      entry.category.update_columns(name: text)
      cell = csv_rows(Entry.where(id: entry.id)).first["category"]
      assert_equal "'#{text}", cell
    end
  end

  test "to_csv neutralises a formula that needs CSV quoting" do
    entry = entries(:groceries)
    text = '=HYPERLINK("http://x","y")'
    entry.update_columns(description: text)
    assert_equal "'#{text}", csv_rows(Entry.where(id: entry.id)).first["description"]
  end

  test "to_csv leaves text that only contains a trigger character later" do
    entry = entries(:groceries)
    [ "a=b", "x-y", "mail@home", " =1", "'=1", "1+1" ].each do |text|
      entry.update_columns(description: text)
      assert_equal text, csv_rows(Entry.where(id: entry.id)).first["description"]
    end
  end

  test "to_csv does not change the date, kind and amount columns" do
    entry = entries(:groceries)
    row = csv_rows(Entry.where(id: entry.id)).first
    assert_equal [ entry.date.iso8601, "expense", "25.5" ], row.values_at("date", "kind", "amount")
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
