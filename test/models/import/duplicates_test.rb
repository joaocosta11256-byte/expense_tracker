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

  def record(description, day, amount: 19.99, category: categories(:food))
    Entry.create!(category: category, amount: amount, description: description, date: Date.new(2026, 3, day))
  end

  def gym_rows(*days) = "Date,Description,Amount\n" + days.map { "2026-03-#{_1.to_s.rjust(2, '0')},Sports club,-19.99\n" }.join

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

  test "another user's entries flag nothing, posted or typed in" do
    record("Office", 10, category: categories(:rent))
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

  test "a row close to an entry typed in by hand is flagged, says which one and is left out" do
    [ 7, 13 ].each do |day|
      entry = record("Swimming", 10)
      import = mapped_import(gym_rows(day))
      row = import.preview.rows.first

      assert_equal [ :recorded, :recorded ], [ row.status, row.flag ], "three days either way"
      assert_equal [ "Swimming", Date.new(2026, 3, 10) ], [ row.match.description, row.match.date ]
      assert_equal [ row ], import.preview.problems
      assert_equal 1, import.preview.counts[:recorded]
      assert_no_difference("Entry.count") { assert_equal :nothing, confirm(import).status }
      entry.destroy!
    end
  end

  test "an entry four days away, of another amount or of the other kind flags nothing" do
    record("Swimming", 10)
    content = gym_rows(6, 14) + "2026-03-10,Sports club,-19.98\n2026-03-10,Sports club,19.99\n"
    rows = mapped_import(content).preview.rows

    assert_equal [ :needs_category ] * 4, rows.map(&:status)
    assert_equal [ nil ], rows.map(&:match).uniq
  end

  test "an income typed in by hand flags an income" do
    record("Refund", 10, category: categories(:salary))
    assert_equal [ :needs_category, :recorded ], statuses(mapped_import(gym_rows(10) + "2026-03-10,Sports club,19.99\n"))
  end

  test "an entry typed in by hand flags one row, the closest in date, and skipping it does not move the warning" do
    record("Swimming", 11)
    import = mapped_import(gym_rows(9, 10, 11, 12))
    assert_equal [ :needs_category, :needs_category, :recorded, :needs_category ], statuses(import)

    import.rows.where(position: 3).update_all(skipped: true)
    assert_equal [ :needs_category, :needs_category, :skipped, :needs_category ], statuses(import)
  end

  test "two entries typed in by hand flag two rows" do
    record("Swimming", 10)
    record("Yoga", 10)
    rows = mapped_import(gym_rows(10, 10, 10)).preview.rows

    assert_equal [ :recorded, :recorded, :needs_category ], rows.map(&:status)
    assert_equal %w[Swimming Yoga], rows.first(2).map { _1.match.description }
  end

  test "with several entries typed in by hand, the closest pairs come first" do
    record("Swimming", 10)
    record("Yoga", 12)

    { [ 12 ] => [ "Yoga" ], [ 12, 15 ] => [ "Yoga", nil ], [ 12, 8 ] => [ "Yoga", "Swimming" ], [ 11, 13 ] => [ "Swimming", "Yoga" ] }.each do |days, expected|
      # Discarded each time, because only three statements can wait
      import = mapped_import(gym_rows(*days))
      assert_equal expected, import.preview.rows.map { _1.match&.description }, days.inspect
      import.destroy!
    end

    record("Pilates", 11)
    assert_equal "Pilates", mapped_import(gym_rows(11)).preview.rows.first.match.description, "the same day comes before the day after"
  end

  test "recurring postings choose their rows in date order" do
    [ 10, 12 ].each { |day| recurring_entries(:gym).entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, day), recurring_on: Date.new(2026, 3, day)) }

    assert_equal [ :recurring, :recurring ], statuses(mapped_import(gym_rows(12, 15)))
  end

  test "an imported entry is not taken for one typed in by hand" do
    confirm(mapped_import(COFFEE))
    assert_equal [ :ready ], statuses(mapped_import("Date,Description,Amount\n2026-03-03,Local Market,-45.30\n"))
  end

  test "a row that is already imported leaves the entry typed in by hand to the next one" do
    confirm(mapped_import(COFFEE))
    record("Groceries", 2, amount: 45.30)

    assert_equal [ :duplicate, :recorded ], statuses(mapped_import)
  end

  test "a row near a recurring posting leaves the entry typed in by hand to the next one" do
    recurring_entries(:gym).entries.create!(category: categories(:food), amount: 19.99, description: "Gym", date: Date.new(2026, 3, 10), recurring_on: Date.new(2026, 3, 10))
    record("Swimming", 10)

    assert_equal [ :recurring, :recorded, :needs_category ], statuses(mapped_import(gym_rows(10, 10, 10)))
  end

  test "a row like an entry typed in by hand can be included, and is then known to later statements" do
    record("Groceries", 2, amount: 45.30)
    import = mapped_import(COFFEE)
    import.rows.second.update!(included_flag: "recorded")

    assert_equal [ :ready ], statuses(import)
    assert_difference("Entry.count", 1) { assert_equal :added, confirm(import).status }
    assert_equal [ :duplicate ], statuses(mapped_import(COFFEE))
  end

  test "an entry typed in after the preview was opened stops the confirmation" do
    import = mapped_import
    seen = import.preview.digest
    record("Groceries", 2, amount: 45.30)

    assert_no_difference("Entry.count") { assert_equal :changed, Import::Confirmation.new(Import.find(import.id)).call(seen).status }
    assert_equal [ :recorded, :ready ], statuses(import)
  end
end
