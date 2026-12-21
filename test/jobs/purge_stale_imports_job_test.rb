require "test_helper"

class PurgeStaleImportsJobTest < ActiveJob::TestCase
  test "purges imports older than 24 hours for every user" do
    old = Import.from_upload(users(:one), uploaded("a,b\n1,2\n"))
    other = Import.from_upload(users(:two), uploaded("a,b\n1,2\n"))
    fresh = Import.from_upload(users(:one), uploaded("a,b\n1,2\n"))
    [ old, other ].each { |import| import.update_columns(created_at: 25.hours.ago, mapped_at: Time.current) }

    PurgeStaleImportsJob.perform_now

    assert_equal 0, ImportRow.where(import_id: [ old.id, other.id ]).count
    assert_not_nil old.reload.purged_at
    assert_not_nil other.reload.purged_at
    assert_equal 2, fresh.rows.count
  end

  test "is scheduled hourly" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "purge_stale_imports")
    assert_equal "PurgeStaleImportsJob", schedule["class"]
    assert_match(/every hour/, schedule["schedule"])
  end
end
