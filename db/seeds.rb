# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# Clear existing data to prevent duplicates if run multiple times
Entry.destroy_all
Category.destroy_all

# Create Categories
income_category = Category.create!(name: "Salário", kind: "income")
expense_category = Category.create!(name: "Supermercado", kind: "expense")

# Create Entries for Income
Entry.create!(amount: 2500.00, date: Date.today.beginning_of_month, description: "Ordenado Mensal", category: income_category)

# Create Entries for Expenses
Entry.create!(amount: 150.50, date: Date.today - 2.days, description: "Continente", category: expense_category)
Entry.create!(amount: 45.90, date: Date.today - 1.day, description: "Pingo Doce", category: expense_category)
Entry.create!(amount: 320.00, date: Date.today, description: "Auchan", category: expense_category)

puts "Database successfully seeded with categories and entries"
