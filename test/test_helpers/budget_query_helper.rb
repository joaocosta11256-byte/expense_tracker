module BudgetQueryHelper
  # Unlike assert_queries_count, includes the ones answered by the cache, which outlives a request in tests
  def count_queries(&block)
    capture_notifications("sql.active_record", &block).size
  end

  def add_budgets(count)
    count.times { |n| users(:one).categories.create!(name: "Budget #{n}", kind: "expense", budget_limit: 50) }
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) { include BudgetQueryHelper }
