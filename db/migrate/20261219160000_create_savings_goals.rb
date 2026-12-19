class CreateSavingsGoals < ActiveRecord::Migration[8.1]
  def change
    create_table :savings_goals do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.decimal :target_amount, precision: 10, scale: 2, null: false
      t.decimal :starting_amount, precision: 10, scale: 2, null: false, default: 0
      t.date :target_date
      t.timestamps
    end

    create_table :savings_contributions do |t|
      t.references :savings_goal, null: false, foreign_key: true
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.date :date, null: false
      t.timestamps
    end
  end
end
