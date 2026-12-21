require "test_helper"

class Import::ConfirmationTest < ActiveSupport::TestCase
  CSV_TEXT = "Date,Description,Amount\n2026-03-02,Local Market,-45.30\n2026-03-05,March payroll,1250.00\n2026-03-06,Corner bakery,-3.50\n"

  setup { @user = users(:one) }

  def mapped_import(content = CSV_TEXT)
    import = Import.from_upload(@user, uploaded(content))
    assert import.update_mapping(number_format: "us", date_column: 0, description_column: 1, amount_column: 2)
    Import.find(import.id)
  end

  def digest(import) = Import.find(import.id).preview.digest

  def confirm(import, seen = digest(import)) = Import::Confirmation.new(import).call(seen)

  test "the ready rows become entries and the statement is gone" do
    import = mapped_import
    result = nil
    assert_difference("Entry.count", 2) { result = confirm(import) }

    assert_equal [ :added, 2 ], [ result.status, result.count ]
    market = Entry.find_by!(description: "Local Market")
    assert_equal [ BigDecimal("45.30"), Date.new(2026, 3, 2), categories(:food) ], [ market.amount, market.date, market.category ]
    assert_equal [ BigDecimal("1250"), categories(:salary) ], Entry.find_by!(description: "March payroll").then { [ _1.amount, _1.category ] }

    import.reload
    assert_equal [ 0, nil, 2 ], [ import.rows.count, import.headers, import.entries_count ]
    assert_not_nil import.confirmed_at
    assert_not_nil import.purged_at
  end
  test "two copies of the import loaded before either confirmed add the entries once" do
    import = mapped_import
    first, second = Import.find(import.id), Import.find(import.id)
    seen = digest(import)
    [ first, second ].each { |copy| copy.records }

    assert_difference("Entry.count", 2) { assert_equal :added, confirm(first, seen).status }
    assert_no_difference("Entry.count") do
      result = confirm(second, seen)
      assert_equal [ :already, 2 ], [ result.status, result.count ]
    end
  end

  test "confirming reads the rows again, not what the object had already loaded" do
    import = mapped_import
    import.table
    Import.find(import.id).rows[1].update!(correction: { "description" => "Local Market corrected" })

    assert_equal :added, confirm(import).status
    assert Entry.exists?(description: "Local Market corrected")
  end

  test "an expired or purged import is gone and adds nothing" do
    { created_at: 25.hours.ago, purged_at: Time.current }.each do |column, value|
      import = mapped_import
      seen = digest(import)
      Import.find(import.id).update_columns(column => value)
      assert_no_difference("Entry.count") { assert_raises(ActiveRecord::RecordNotFound, column.to_s) { confirm(import, seen) } }
    end
  end

  test "an import whose columns were never chosen is not confirmed" do
    import = Import.from_upload(@user, uploaded(CSV_TEXT))
    assert_no_difference("Entry.count") { assert_equal :unmapped, confirm(import, "x").status }
    assert_nil import.reload.purged_at
  end

  test "with no ready row nothing is confirmed, so the statement is not thrown away" do
    import = mapped_import("Date,Description,Amount\n2026-03-06,Corner bakery,-3.50\n")
    assert_equal :nothing, confirm(import).status
    assert_equal [ nil, nil, 2 ], [ import.reload.confirmed_at, import.purged_at, import.rows.count ]
  end

  test "a preview that changed since it was seen is not written" do
    import = mapped_import
    seen = digest(import)
    Import.find(import.id).rows[3].update!(category_id: categories(:food).id)

    assert_no_difference("Entry.count") { assert_equal :changed, confirm(import, seen).status }
    assert_nil import.reload.confirmed_at
    assert_difference("Entry.count", 3) { assert_equal :added, confirm(Import.find(import.id)).status }
  end

  test "a failure halfway leaves no entries and keeps the statement" do
    import = mapped_import
    seen = digest(import)
    original = Entry.method(:create!)
    created = 0
    Entry.define_singleton_method(:create!) do |*args, **attributes|
      raise ActiveRecord::RecordInvalid if (created += 1) > 1

      original.call(*args, **attributes)
    end

    assert_no_difference("Entry.count") { assert_raises(ActiveRecord::RecordInvalid) { confirm(import, seen) } }
    assert_equal [ nil, nil, 4 ], [ import.reload.confirmed_at, import.purged_at, import.rows.count ]
  ensure
    Entry.singleton_class.remove_method(:create!)
  end

  test "a chosen category that was deleted or changed kind is left out or noticed" do
    chosen = @user.categories.create!(name: "Eating out", kind: "expense")
    import = mapped_import
    Import.find(import.id).rows[3].update!(category_id: chosen.id)
    seen = digest(import)
    chosen.destroy!
    assert_no_difference("Entry.count") { assert_equal :changed, confirm(Import.find(import.id), seen).status }
    assert_nil Import.find(import.id).rows[3].category_id

    categories(:food).update!(kind: "income")
    assert_difference("Entry.count", 1) { assert_equal :added, confirm(Import.find(import.id)).status }
    assert_equal [ "March payroll" ], Entry.last(1).map(&:description)
  end

  test "the description is not written to the log" do
    marker = "ZZ-CONFIRM-MARKER-5521"
    import = mapped_import("Date,Description,Amount\n2026-03-02,Local Market #{marker},-1.00\n")
    seen = digest(import)
    log = Rails.root.join("log/test.log")
    start = File.size(log)

    assert_equal :added, confirm(import, seen).status
    written = File.binread(log, File.size(log) - start, start)
    assert_match "INSERT INTO \"entries\"", written
    assert_no_match marker, written
  end
end
