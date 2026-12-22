# The data attributes of a delete button that opens the confirmation dialog (confirm_dialog_controller.js).
# The message holds user text, so the controller must show it as text, never as markup.
module DeleteConfirmationHelper
  def delete_confirmation_for(record, **counts)
    title, message = send(:"#{record.model_name.element}_confirmation", record, **counts)
    { turbo_confirm: message, confirm_title: title }
  end

  private
    def entry_confirmation(entry)
      [ "Delete this entry?", %(Delete "#{entry.description}" (#{format_currency(entry.amount)}) from #{entry.date}#{", with its receipt" if entry.receipt.attached?}? This can't be undone.) ]
    end

    # The only attachments in the app are entry receipts
    def attachment_confirmation(receipt)
      [ "Delete this receipt?", %(Delete the receipt of "#{receipt.record.description}"? The entry is kept. This can't be undone.) ]
    end

    # Counts can be passed in, so a list of categories doesn't run two queries per row
    def category_confirmation(category, entries: category.entries.count, receipts: category.entries.joins(:receipt_attachment).count, recurring_entries: category.recurring_entries.count, rules: category.categorization_rules.count)
      parts = []
      parts << pluralize(entries, "entry", "entries") if entries.positive?
      parts << pluralize(receipts, "receipt") if receipts.positive?
      parts << pluralize(recurring_entries, "recurring entry", "recurring entries") if recurring_entries.positive?
      parts << pluralize(rules, "rule") if rules.positive?
      effect = parts.any? ? "This also deletes its #{parts.to_sentence}." : "It has no entries, recurring entries or rules."
      [ "Delete this category?", %(Delete "#{category.name}"? #{effect} This can't be undone.) ]
    end

    def categorization_rule_confirmation(rule)
      [ "Delete this rule?", %(Delete the rule for "#{rule.pattern}" (#{rule.category.name})? Rows already imported keep their category.) ]
    end

    def import_confirmation(import)
      [ "Discard this import?", "Discard the statement uploaded on #{import.created_at.to_date} (#{pluralize(import.row_count, 'row')})? Nothing has been added to your entries." ]
    end

    def recurring_entry_confirmation(recurring_entry)
      [ "Delete this recurring entry?",
        %(Delete "#{recurring_entry.description}" (#{format_currency(recurring_entry.amount)}, #{recurring_entry.frequency})? Entries already posted are kept; no more will be posted.) ]
    end

    def savings_goal_confirmation(goal)
      count = goal.contributions.count
      history =
        case count
        when 0 then ""
        when 1 then " and its 1 deposit or withdrawal"
        else " and its #{count} deposits and withdrawals"
        end
      [ "Delete this goal?", %(Delete "#{goal.name}"#{history}? This can't be undone.) ]
    end

    def savings_contribution_confirmation(contribution)
      amount = format_currency(contribution.amount.abs)
      kind, direction = contribution.amount.negative? ? %w[ withdrawal up ] : %w[ deposit down ]
      [ "Delete this #{kind}?", "Delete the #{amount} #{kind} from #{contribution.date}? The goal's saved total goes #{direction} by #{amount}." ]
    end
end
