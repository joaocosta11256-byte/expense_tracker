require "test_helper"

class Import::DuplicatesTest < ActiveSupport::TestCase
  CSV_TEXT = "Date,Description,Amount\n2026-03-02,Local Market,-45.30\n2026-03-02,Local Market,-45.30\n"

  setup { @user = users(:one) }

  def mapped_import(content = CSV_TEXT, user: @user)
    import = Import.from_upload(user, uploaded(content))
    assert import.update_mapping(number_format: "us", date_column: 0, description_column: 1, amount_column: 2)
    Import.find(import.id)
  end

  def confirm(import) = Import::Confirmation.new(import).call(Import.find(import.id).preview.digest)

  def statuses(import) = Import.find(import.id).preview.rows.map(&:status)

  test "rows of a statement that was already imported are flagged and left out" do
    assert_difference("Entry.count", 2) { confirm(mapped_import) }
    again = mapped_import

    assert_equal [ :duplicate, :duplicate ], statuses(again)
    assert_no_difference("Entry.count") { assert_equal :nothing, confirm(again).status }
  end
  test "the same line twice is two entries, and only as many as were imported are flagged" do
    confirm(mapped_import("Date,Description,Amount\n2026-03-02,Local Market,-45.30\n"))
    again = mapped_import("Date,Description,Amount\n02/03/2026,  LOCAL   Markét,-45.3\n2026-03-02,Local Market,-45.30\n2026-03-02,Local Market,45.30\n")

    assert_equal [ :duplicate, :ready ], statuses(again).first(2)
    assert_not_equal :duplicate, statuses(again).third, "income is not the same as an expense"
  end

  test "correcting a row does not hide it from the next upload" do
    first = mapped_import("Date,Description,Amount\n2026-03-02,Local Market,-45.30\n")
    first.rows.second.update!(correction: { "date" => "2026-03-04", "amount" => "-40.0", "description" => "Market" }, category: categories(:food))
    confirm(first)

    assert_equal [ :duplicate ], statuses(mapped_import("Date,Description,Amount\n2026-03-02,Local Market,-45.30\n"))
  end

  test "keys are per user, and deleting the entry lets the row in again" do
    confirm(mapped_import)
    theirs = mapped_import(user: users(:two))
    theirs.rows.drop(1).each { _1.update!(category: categories(:rent)) }
    assert_equal [ :ready, :ready ], statuses(theirs)
    assert_difference("Entry.count", 2) { confirm(theirs) }

    @user.entries.where(description: "Local Market").destroy_all
    assert_equal [ :ready, :ready ], statuses(mapped_import)
  end

  test "a duplicate included by hand is numbered, so later statements know about it" do
    confirm(mapped_import)
    again = mapped_import
    again.rows.second.update!(included_flag: "duplicate")

    assert_equal [ :ready, :duplicate ], statuses(again)
    assert_difference("Entry.count", 1) { assert_equal :added, confirm(again).status }
    assert_equal 3, Entry.order(:id).last.import_occurrence
    assert_equal [ :duplicate, :duplicate ], statuses(mapped_import)
  end

  test "a row close to what a recurring entry posted is flagged and left out until included" do
    gym = recurring_entries(:gym)
    # Two postings, as each accounts for one row only
    [ 10, 9 ].each { gym.entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 10), recurring_on: Date.new(2026, 3, _1)) }
    content = "Date,Description,Amount\n" + [ 7, 13, 6, 14 ].map { "2026-03-#{_1.to_s.rjust(2, '0')},Sports club,-19.99\n" }.join +
              "2026-03-10,Sports club,-19.98\n2026-03-10,Sports club,19.99\n"
    import = mapped_import(content)

    assert_equal [ :recurring, :recurring ], statuses(import).first(2), "three days either way"
    assert_equal [ :needs_category ] * 4, statuses(import).drop(2), "further, another amount or income"

    import.rows.second.update!(included_flag: "recurring", category: categories(:food))
    assert_equal :ready, statuses(import).first
  end

  test "an ordinary entry or another user's recurring one flags nothing" do
    Entry.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 10))
    recurring_entries(:office).entries.create!(category: categories(:rent), amount: 19.99, description: "Office", date: Date.new(2026, 3, 10), recurring_on: Date.new(2026, 3, 10))

    assert_equal [ :needs_category ], statuses(mapped_import("Date,Description,Amount\n2026-03-10,Sports club,-19.99\n"))
  end

  test "two imports of one statement, both reviewed before either is confirmed, add it once" do
    first, second = mapped_import, mapped_import
    seen = second.preview.digest

    assert_difference("Entry.count", 2) { confirm(first) }
    assert_no_difference("Entry.count") { assert_equal :nothing, Import::Confirmation.new(Import.find(second.id)).call(seen).status }
  end

  test "another mapping also forgets what was included by hand" do
    import = mapped_import
    import.rows.second.update!(included_flag: "duplicate")
    assert Import.find(import.id).update_mapping(number_format: "eu", date_column: 0, description_column: 1, amount_column: 2)
    assert_nil import.rows.reload.second.included_flag
  end
  test "including a row flagged as recurring does not also include it once it is a duplicate" do
    recurring_entries(:gym).entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 10), recurring_on: Date.new(2026, 3, 10))
    content = "Date,Description,Amount\n2026-03-10,Local Market,-19.99\n"
    first, second = mapped_import(content), mapped_import(content)
    [ first, second ].each { _1.rows.second.update!(included_flag: "recurring") }
    seen = second.preview.digest

    assert_difference("Entry.count", 1) { confirm(first) }
    assert_equal [ :duplicate ], statuses(second)
    assert_no_difference("Entry.count") { Import::Confirmation.new(Import.find(second.id)).call(seen) }
  end

  test "one recurring posting flags one row, the closest in date" do
    recurring_entries(:gym).entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 11), recurring_on: Date.new(2026, 3, 11))
    content = "Date,Description,Amount\n" + [ 10, 11, 12 ].map { "2026-03-#{_1},Sports club,-19.99\n" }.join

    assert_equal [ :needs_category, :recurring, :needs_category ], statuses(mapped_import(content))
  end
  test "skipping the row flagged as recurring does not move the warning to its neighbour" do
    recurring_entries(:gym).entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 11), recurring_on: Date.new(2026, 3, 11))
    import = mapped_import("Date,Description,Amount\n" + [ 10, 11, 12 ].map { "2026-03-#{_1},Sports club,-19.99\n" }.join)
    import.rows.where(position: 2).update_all(skipped: true)

    assert_equal [ :needs_category, :skipped, :needs_category ], statuses(import)
  end

  COFFEE = "Date,Description,Amount\n2026-03-02,Local Market,-45.30\n".freeze

  test "a second real purchase added by hand is not added again by the full statement" do
    confirm(mapped_import(COFFEE))
    second_export = mapped_import(COFFEE)
    second_export.rows.second.update!(included_flag: "duplicate")
    assert_difference("Entry.count", 1) { confirm(second_export) }

    assert_equal [ :duplicate, :duplicate ], statuses(mapped_import)
  end

  test "it counts what was imported, not which line of the file it was" do
    first = mapped_import
    first.rows.second.update!(skipped: true)
    assert_difference("Entry.count", 1) { confirm(first) }

    assert_equal [ :duplicate ], statuses(mapped_import(COFFEE))
    again = mapped_import
    again.rows.second.update!(skipped: true)
    assert_equal [ :skipped, :ready ], statuses(again), "skipping the flagged line does not move the flag"
  end

  test "a deleted entry frees its number while the other one still counts" do
    confirm(mapped_import)
    @user.entries.where(import_occurrence: 1).destroy_all
    again = mapped_import

    assert_equal [ :duplicate, :ready ], statuses(again)
    confirm(again)
    assert_equal [ 1, 2 ], @user.entries.where.not(import_key: nil).pluck(:import_occurrence).sort
  end

  test "two statements both including the same duplicate by hand do not both go through unseen" do
    confirm(mapped_import(COFFEE))
    first, second = mapped_import(COFFEE), mapped_import(COFFEE)
    [ first, second ].each { _1.rows.second.update!(included_flag: "duplicate") }
    seen = second.preview.digest
    confirm(first)

    assert_no_difference("Entry.count") { assert_equal :changed, Import::Confirmation.new(Import.find(second.id)).call(seen).status }
  end

  test "a posting four days away flags nothing, even with no closer row" do
    recurring_entries(:gym).entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 10), recurring_on: Date.new(2026, 3, 10))

    [ "06", "14" ].each do |day|
      # The second line widens the file's date range, so the posting is read and compared row by row
      content = "Date,Description,Amount\n2026-03-#{day},Sports club,-19.99\n2026-03-10,Bakery,-1.00\n"
      assert_equal [ :needs_category, :needs_category ], statuses(mapped_import(content)), day
    end
  end
  test "a row that is already imported still takes its posting, so the warning does not move on" do
    recurring_entries(:gym).entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 10), recurring_on: Date.new(2026, 3, 10))
    gym = "Date,Description,Amount\n2026-03-10,Sports club,-19.99\n"
    import = mapped_import(gym)
    import.rows.second.update!(included_flag: "recurring", category: categories(:food))
    confirm(import)

    assert_equal [ :duplicate, :needs_category ], statuses(mapped_import(gym + "2026-03-12,Cinema,-19.99\n"))
  end
end
