require "test_helper"
require "open3"

class DevelopmentLoggingTest < ActiveSupport::TestCase
  # Runs in a real development process, on a throwaway in-memory database with the app's own tables
  SCRIPT = <<~RUBY
    abort "not in memory" unless ActiveRecord::Base.connection_db_config.database == ":memory:"
    ActiveRecord::Schema.verbose = false
    load Rails.root.join("db/schema.rb")
    ActiveRecord::Base.logger = Logger.new($stdout)

    user = User.create!(email_address: "marker@example.com", password: "violet-harbour-lantern")
    category = user.categories.create!(name: "marker-category", kind: "expense", budget_limit: 71001.11)
    category.entries.create!(amount: 71002.22, date: Date.current, description: "marker-entry")
    category.recurring_entries.create!(amount: 71003.33, description: "marker-recurring", frequency: "monthly", starts_on: Date.tomorrow)
    user.categorization_rules.create!(category: category, pattern: "Marker-Rule")
    goal = user.savings_goals.create!(name: "marker-goal", target_amount: 71004.44, starting_amount: 71005.55)
    goal.contributions.create!(amount: 71006.66, date: Date.current)
    category.update!(name: "marker-renamed", budget_limit: 71007.77)
    user.categories.find_by(name: "marker-renamed")
  RUBY

  test "the development log does not show the values written to the database" do
    env = { "RAILS_ENV" => "development", "DATABASE_URL" => "sqlite3::memory:" }
    output, status = Open3.capture2e(env, "bin/rails", "runner", SCRIPT, chdir: Rails.root.to_s)

    assert status.success?, output
    %w[ categories entries recurring_entries categorization_rules savings_goals savings_contributions ].each do |table|
      assert_match "INSERT INTO \"#{table}\"", output
    end
    assert_match 'UPDATE "categories"', output
    assert_match '["kind", "expense"]', output
    assert_empty output.scan(/marker-\w+|7100\d\.\d+/i).uniq
  end

  test "every amount column is filtered" do
    connection = ActiveRecord::Base.connection
    amounts = connection.tables.flat_map { |table| connection.columns(table).select { |column| column.type == :decimal }.map(&:name) }

    assert_includes amounts, "budget_limit"
    assert_empty amounts.reject { |name| filtered?(name) }
  end

  test "request parameters with amounts, names and rule patterns are filtered" do
    assert_equal({ "category" => { "name" => "[FILTERED]", "budget_limit" => "[FILTERED]", "kind" => "expense" } },
      filter.filter({ "category" => { "name" => "Rent", "budget_limit" => "900", "kind" => "expense" } }))
    %w[ amount pattern target_amount starting_amount ].each { |name| assert filtered?(name), name }
  end

  test "columns that only contain the word name stay readable" do
    %w[ class_name queue_name service_name hostname ].each { |name| assert_not filtered?(name), name }
  end

  private
    def filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    def filtered?(name) = filter.filter_param(name, "value") == "[FILTERED]"
end
