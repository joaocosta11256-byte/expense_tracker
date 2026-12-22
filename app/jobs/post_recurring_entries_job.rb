# Runs for every user, so like PurgeStaleImportsJob it doesn't go through Current.user;
# each entry is posted to its own recurring entry's category.
class PostRecurringEntriesJob < ApplicationJob
  def perform
    RecurringEntry.due.find_each do |recurring_entry|
      recurring_entry.post_due_entries
    rescue ActiveRecord::ActiveRecordError => error
      logger.error "Recurring entry #{recurring_entry.id} not posted: #{error.class}"
      Rails.error.report(error, context: { recurring_entry_id: recurring_entry.id })
    end
  end
end
