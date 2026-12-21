require "test_helper"
require "open3"

class DevelopmentLoggingTest < ActiveSupport::TestCase
  # Runs in a real development process, on a throwaway in-memory database
  SCRIPT = <<~RUBY
    abort "not in memory" unless ActiveRecord::Base.connection_db_config.database == ":memory:"
    ActiveRecord::Base.connection.create_table(:notes) { |table| table.string :description }
    ActiveRecord::Base.logger = Logger.new($stdout)
    Class.new(ActiveRecord::Base) { self.table_name = "notes" }.create!(description: "private-marker")
  RUBY

  test "the development log does not show the values written to the database" do
    env = { "RAILS_ENV" => "development", "DATABASE_URL" => "sqlite3::memory:" }
    output, status = Open3.capture2e(env, "bin/rails", "runner", SCRIPT, chdir: Rails.root.to_s)

    assert status.success?, output
    assert_match "INSERT INTO", output
    assert_no_match "private-marker", output
  end
end
