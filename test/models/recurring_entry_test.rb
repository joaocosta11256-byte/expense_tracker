require "test_helper"

class RecurringEntryTest < ActiveSupport::TestCase
  setup { travel_to Time.zone.local(2027, 1, 15, 12) }

  test "the first due date is the start date when it is today or later" do
    assert_equal Date.new(2027, 1, 15), create_recurring(starts_on: "2027-01-15").next_due_on
    assert_equal Date.new(2027, 2, 3), create_recurring(starts_on: "2027-02-03").next_due_on
  end

  test "a start date in the past never backfills, it only sets the day" do
    recurring = create_recurring(starts_on: "2025-06-10")

    assert_equal Date.new(2027, 2, 10), recurring.next_due_on
    assert_no_difference("Entry.count") { recurring.post_due_entries }
  end

  test "posting creates the entry and moves on to the next month" do
    recurring = create_recurring(starts_on: "2027-01-15")

    assert_difference("Entry.count", 1) { recurring.post_due_entries }

    entry = recurring.entries.last
    assert_equal [ 30, "Streaming", Date.new(2027, 1, 15), categories(:food) ],
                 [ entry.amount, entry.description, entry.date, entry.category ]
    assert_equal Date.new(2027, 2, 15), recurring.reload.next_due_on
  end

  test "nothing is posted before the due date" do
    recurring = create_recurring(starts_on: "2027-01-16")
    assert_no_difference("Entry.count") { recurring.post_due_entries }
  end

  test "posting twice on the same day creates a single entry" do
    recurring = create_recurring(starts_on: "2027-01-15")
    stale_copy = RecurringEntry.find(recurring.id)

    assert_difference("Entry.count", 1) do
      recurring.post_due_entries
      stale_copy.post_due_entries
    end
  end

  test "the database rejects a second entry for the same occurrence" do
    recurring = create_recurring(starts_on: "2027-01-15")
    recurring.post_due_entries

    assert_raises(ActiveRecord::RecordNotUnique) { recurring.entries.last.dup.save! }
  end

  test "occurrences missed while the app was down are posted on their own dates" do
    recurring = create_recurring(starts_on: "2027-01-15")
    travel_to Time.zone.local(2027, 3, 20, 12)

    recurring.post_due_entries

    assert_equal [ Date.new(2027, 1, 15), Date.new(2027, 2, 15), Date.new(2027, 3, 15) ],
                 recurring.entries.order(:date).pluck(:date)
    assert_equal Date.new(2027, 4, 15), recurring.next_due_on
  end

  test "day 31 falls on the last day of shorter months and goes back to 31" do
    recurring = create_recurring(starts_on: "2027-01-31")
    travel_to Time.zone.local(2027, 4, 30, 12)

    recurring.post_due_entries

    assert_equal [ Date.new(2027, 1, 31), Date.new(2027, 2, 28), Date.new(2027, 3, 31), Date.new(2027, 4, 30) ],
                 recurring.entries.order(:date).pluck(:date)
  end

  test "a yearly entry on 29 February falls on the 28th in common years" do
    recurring = create_recurring(starts_on: "2024-02-29", frequency: "yearly")
    assert_equal Date.new(2027, 2, 28), recurring.next_due_on

    travel_to Time.zone.local(2028, 2, 29, 12)
    recurring.post_due_entries
    assert_equal [ Date.new(2027, 2, 28), Date.new(2028, 2, 29) ], recurring.entries.order(:date).pluck(:date)
  end

  test "a paused entry posts nothing and resuming skips what was missed" do
    recurring = create_recurring(starts_on: "2027-01-20", active: false)
    travel_to Time.zone.local(2027, 3, 25, 12)
    assert_no_difference("Entry.count") { recurring.post_due_entries }

    recurring.update!(active: true)

    assert_equal Date.new(2027, 4, 20), recurring.next_due_on
  end

  test "changing the schedule on a posting day doesn't post that day again" do
    recurring = create_recurring(starts_on: "2027-01-15")
    recurring.post_due_entries
    recurring.entries.destroy_all

    recurring.update!(frequency: "yearly")

    assert_equal Date.new(2028, 1, 15), recurring.next_due_on
  end

  test "changing the amount keeps the schedule and past entries" do
    recurring = create_recurring(starts_on: "2027-01-15")
    recurring.post_due_entries

    recurring.update!(amount: 45)

    assert_equal Date.new(2027, 2, 15), recurring.next_due_on
    assert_equal 30, recurring.entries.last.amount
  end

  test "deleting it keeps the entries already posted" do
    recurring = create_recurring(starts_on: "2027-01-15")
    recurring.post_due_entries
    entry = recurring.entries.last

    recurring.destroy!

    assert_nil entry.reload.recurring_entry_id
  end

  test "deleting its category deletes it too" do
    recurring = create_recurring(starts_on: "2027-01-15")
    recurring.post_due_entries

    categories(:food).destroy!

    assert_not RecurringEntry.exists?(recurring.id)
  end

  test "requires a positive amount, a description, a start date and a known frequency" do
    recurring = RecurringEntry.new(category: categories(:food), amount: 0, frequency: "weekly")

    assert_not recurring.valid?
    assert_equal %i[amount description frequency starts_on], recurring.errors.attribute_names.sort
  end

  test "revising posts what is already due on the old terms first" do
    recurring = create_recurring(starts_on: "2027-01-15")
    travel_to Time.zone.local(2027, 1, 20, 12)

    assert recurring.revise(amount: 45, starts_on: "2027-01-25")

    assert_equal [ [ Date.new(2027, 1, 15), 30 ] ], recurring.entries.pluck(:date, :amount)
    assert_equal Date.new(2027, 1, 25), recurring.next_due_on
  end

  test "revising a copy loaded before the job ran uses the current schedule" do
    recurring = create_recurring(starts_on: "2027-01-15")
    stale_copy = RecurringEntry.find(recurring.id)
    recurring.post_due_entries

    assert_no_difference("Entry.count") { stale_copy.revise(frequency: "yearly") }

    assert_equal Date.new(2028, 1, 15), recurring.reload.next_due_on
  end

  test "revising with invalid data changes nothing" do
    recurring = create_recurring(starts_on: "2027-02-15")

    assert_not recurring.revise(amount: "")
    assert_equal 30, recurring.reload.amount
  end

  test "amounts too large for the column and a blank active are rejected" do
    recurring = RecurringEntry.new(amount: "1e400", active: "")
    recurring.validate

    assert recurring.errors.include?(:amount)
    assert recurring.errors.include?(:active)
  end

  private
    def create_recurring(**attributes)
      RecurringEntry.create!(category: categories(:food), amount: 30, description: "Streaming", frequency: "monthly", **attributes)
    end
end
