require "test_helper"
require "fugit"

class PostRecurringEntriesJobTest < ActiveJob::TestCase
  test "posts every user's due entries into their own category" do
    recurring_entries(:gym, :office).each { |recurring| recurring.update_columns(next_due_on: Date.current) }

    assert_difference -> { users(:one).entries.count } => 1, -> { users(:two).entries.count } => 1 do
      PostRecurringEntriesJob.perform_now
    end
  end

  test "leaves entries that are paused or not due alone" do
    recurring_entries(:gym).update_columns(next_due_on: Date.current, active: false)

    assert_no_difference("Entry.count") { PostRecurringEntriesJob.perform_now }
  end

  test "one entry that can't be posted is reported and doesn't stop the others" do
    recurring_entries(:gym, :office).each { |recurring| recurring.update_columns(next_due_on: Date.current) }
    # find_each goes by id, so break the first one
    recurring_entries(:gym, :office).min_by(&:id).update_columns(description: "")

    assert_error_reported(ActiveRecord::RecordInvalid) do
      assert_difference("Entry.count", 1) { PostRecurringEntriesJob.perform_now }
    end
  end

  test "is scheduled in development and production" do
    %w[development production].each do |env|
      tasks = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).fetch(env)
      assert_equal "PostRecurringEntriesJob", tasks.dig("post_recurring_entries", "class")
      assert Fugit.parse(tasks.dig("post_recurring_entries", "schedule"))
    end
  end
end
