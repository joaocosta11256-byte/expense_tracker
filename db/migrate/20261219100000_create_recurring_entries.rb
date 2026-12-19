class CreateRecurringEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :recurring_entries do |t|
      t.references :category, null: false, foreign_key: true
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :description, null: false
      t.string :frequency, null: false
      t.date :starts_on, null: false
      t.date :next_due_on, null: false
      t.date :last_posted_on
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :recurring_entries, [ :active, :next_due_on ]

    add_reference :entries, :recurring_entry, index: false, foreign_key: { on_delete: :nullify }
    # The occurrence an entry was posted for. Separate from date, which the user can edit.
    add_column :entries, :recurring_on, :date
    add_index :entries, [ :recurring_entry_id, :recurring_on ], unique: true
  end
end
