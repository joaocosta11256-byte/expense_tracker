# Idempotent demo data, loaded with bin/rails db:seed (or db:setup / db:reset).
# Local demo account, documented in the README. Development only, so a known password never reaches a real deployment.
return unless Rails.env.development?

demo = User.find_or_create_by!(email_address: "demo@example.com") do |user|
  user.password = "sunny-ledger-garden"
end

# Reset only the demo user's data so re-running the seeds doesn't duplicate it
demo.categories.destroy_all

# Clamped to the 1st so every demo entry lands in the current month and the budget bars show on the dashboard
days_ago = ->(days) { [ Date.current - days, Date.current.beginning_of_month ].max }

salary = demo.categories.create!(name: "Salary", kind: "income")
groceries = demo.categories.create!(name: "Groceries", kind: "expense", budget_limit: 800)
rent = demo.categories.create!(name: "Rent", kind: "expense", budget_limit: 900)
transport = demo.categories.create!(name: "Transport", kind: "expense", budget_limit: 60)

month_start = Date.current.beginning_of_month

# Six months of history, so the insights have something to compare with. Marked as already posted this month,
# or the job would post the salary and rent a second time when seeding on the 1st
[ [ salary, 2500.00, "Monthly salary" ], [ rent, 850.00, "Monthly rent" ] ].each do |category, amount, description|
  recurring_entry = category.recurring_entries.create!(amount: amount, description: description, frequency: "monthly",
    starts_on: month_start << 6, last_posted_on: month_start)
  6.downto(0) do |n|
    recurring_entry.entries.create!(category: category, amount: amount, description: description, date: month_start << n, recurring_on: month_start << n)
  end
end

6.downto(1) do |n|
  month = month_start << n
  variation = n % 3 * 4.5
  groceries.entries.create!(amount: 82.40 + variation, date: month + 3, description: "Supermarket")
  groceries.entries.create!(amount: 38.20 + variation, date: month + 10, description: "Farmers market")
  groceries.entries.create!(amount: 91.75 - variation, date: month + 17, description: "Supermarket")
  groceries.entries.create!(amount: 76.30 + variation, date: month + 25, description: "Supermarket")
  transport.entries.create!(amount: 45.00, date: month + 1, description: "Monthly transit pass")
  transport.entries.create!(amount: 9.50 + variation, date: month + 20, description: "Taxi")
end

# Budgets end up green (Groceries ~65%), amber (Rent ~94%) and red (Transport ~125%)
groceries.entries.create!(amount: 150.50, date: days_ago.(2), description: "Farmers market")
groceries.entries.create!(amount: 45.90, date: days_ago.(1), description: "Bakery")
groceries.entries.create!(amount: 320.00, date: days_ago.(0), description: "Supermarket")
transport.entries.create!(amount: 45.00, date: days_ago.(5), description: "Monthly transit pass")
transport.entries.create!(amount: 30.00, date: days_ago.(3), description: "Taxi")

demo.savings_goals.destroy_all
holiday = demo.savings_goals.create!(name: "Summer holiday", target_amount: 1500, starting_amount: 200, target_date: Date.current + 10.months)
3.times { |n| holiday.contributions.create!(amount: 120, date: Date.current << n) }
demo.savings_goals.create!(name: "Emergency fund", target_amount: 5000, starting_amount: 1800)

puts "Seeded demo user demo@example.com (password: sunny-ledger-garden) with categories, entries, recurring entries and savings goals"
