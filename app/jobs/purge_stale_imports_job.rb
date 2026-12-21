# Statements are sensitive: an import nobody confirmed is deleted after 24 hours. Runs for every user,
# so like PostRecurringEntriesJob it is outside Current.user.
class PurgeStaleImportsJob < ApplicationJob
  def perform
    Import.purge_stale
  end
end
