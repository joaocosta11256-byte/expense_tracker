require "test_helper"

class DeleteConfirmationHelperTest < ActionView::TestCase
  include ApplicationHelper

  test "entry names the description, amount and date" do
    entry = entries(:groceries)
    data = delete_confirmation_for(entry)

    assert_equal "Delete this entry?", data[:confirm_title]
    assert_equal %(Delete "Groceries" (25.50 €) from #{entry.date}? This can't be undone.), data[:turbo_confirm]
  end

  test "entry and category say that receipts go too" do
    attach_receipt(entries(:groceries))
    entry = entries(:groceries)

    assert_equal %(Delete "Groceries" (25.50 €) from #{entry.date}, with its receipt? This can't be undone.), delete_confirmation_for(entry)[:turbo_confirm]
    assert_equal %(Delete "Food"? This also deletes its 1 entry, 1 receipt, 1 recurring entry, and 1 rule. This can't be undone.), delete_confirmation_for(categories(:food))[:turbo_confirm]
    assert_match "2 receipts", delete_confirmation_for(categories(:food), entries: 3, receipts: 2)[:turbo_confirm]
  end

  test "receipt names the entry it belongs to" do
    attach_receipt(entries(:groceries))
    data = delete_confirmation_for(entries(:groceries).receipt_attachment)

    assert_equal "Delete this receipt?", data[:confirm_title]
    assert_equal %(Delete the receipt of "Groceries"? The entry is kept. This can't be undone.), data[:turbo_confirm]
  end

  test "category counts its entries, recurring entries and rules" do
    data = delete_confirmation_for(categories(:food), entries: 3, recurring_entries: 1, rules: 2)

    assert_equal "Delete this category?", data[:confirm_title]
    assert_equal %(Delete "Food"? This also deletes its 3 entries, 1 recurring entry, and 2 rules. This can't be undone.), data[:turbo_confirm]
  end

  test "category with nothing attached says so" do
    data = delete_confirmation_for(categories(:food), entries: 0, recurring_entries: 0, rules: 0)

    assert_equal %(Delete "Food"? It has no entries, recurring entries or rules. This can't be undone.), data[:turbo_confirm]
  end

  test "category with a single entry uses the singular" do
    data = delete_confirmation_for(categories(:food), entries: 1, recurring_entries: 0, rules: 0)

    assert_equal %(Delete "Food"? This also deletes its 1 entry. This can't be undone.), data[:turbo_confirm]
  end

  test "category counts its rules when none are passed in" do
    data = delete_confirmation_for(categories(:food))

    assert_equal %(Delete "Food"? This also deletes its 1 entry, 1 recurring entry, and 1 rule. This can't be undone.), data[:turbo_confirm]
  end

  test "rule names the text and the category" do
    data = delete_confirmation_for(categorization_rules(:market))

    assert_equal "Delete this rule?", data[:confirm_title]
    assert_equal %(Delete the rule for "market" (Food)? Rows already imported keep their category.), data[:turbo_confirm]
  end

  test "recurring entry says posted entries are kept" do
    data = delete_confirmation_for(recurring_entries(:gym))

    assert_equal "Delete this recurring entry?", data[:confirm_title]
    assert_equal %(Delete "Gym" (30.00 €, monthly)? Entries already posted are kept; no more will be posted.), data[:turbo_confirm]
  end

  test "goal counts its history" do
    data = delete_confirmation_for(savings_goals(:holiday))

    assert_equal "Delete this goal?", data[:confirm_title]
    assert_equal %(Delete "Holiday" and its 1 deposit or withdrawal? This can't be undone.), data[:turbo_confirm]
  end

  test "deposit says the saved total goes down" do
    contribution = savings_contributions(:holiday_first)
    data = delete_confirmation_for(contribution)

    assert_equal "Delete this deposit?", data[:confirm_title]
    assert_equal "Delete the 50.00 € deposit from #{contribution.date}? The goal's saved total goes down by 50.00 €.", data[:turbo_confirm]
  end

  test "withdrawal uses the absolute amount and says the total goes up" do
    contribution = savings_goals(:holiday).contributions.new(amount: -20, date: Date.current)
    data = delete_confirmation_for(contribution)

    assert_equal "Delete this withdrawal?", data[:confirm_title]
    assert_equal "Delete the 20.00 € withdrawal from #{contribution.date}? The goal's saved total goes up by 20.00 €.", data[:turbo_confirm]
  end
end
