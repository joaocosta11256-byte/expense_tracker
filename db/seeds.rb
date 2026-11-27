# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# Local demo account, documented in the README. Development only, so a known password never reaches a real deployment.
return unless Rails.env.development?

demo = User.find_or_create_by!(email_address: "demo@example.com") do |user|
  user.password = "sunny-ledger-garden"
end

# Reset only the demo user's data so re-running the seeds doesn't duplicate it
demo.categories.destroy_all

# Create Categories
income_category = demo.categories.create!(name: "Salário", kind: "income")
expense_category = demo.categories.create!(name: "Supermercado", kind: "expense")

# Create Entries for Income
Entry.create!(amount: 2500.00, date: Date.today.beginning_of_month, description: "Ordenado Mensal", category: income_category)

# Create Entries for Expenses
Entry.create!(amount: 150.50, date: Date.today - 2.days, description: "Continente", category: expense_category)
Entry.create!(amount: 45.90, date: Date.today - 1.day, description: "Pingo Doce", category: expense_category)
Entry.create!(amount: 320.00, date: Date.today, description: "Auchan", category: expense_category)

puts "Seeded demo user demo@example.com (password: sunny-ledger-garden) with categories and entries"
