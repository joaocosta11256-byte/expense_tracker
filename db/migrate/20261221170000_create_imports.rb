class CreateImports < ActiveRecord::Migration[8.1]
  def change
    create_table :imports do |t|
      t.references :user, null: false, foreign_key: true
      t.string :delimiter
      t.integer :header_row, null: false, default: 0
      t.integer :row_count, null: false, default: 0
      t.text :headers
      t.string :signature
      t.string :number_format
      t.integer :date_column
      t.integer :description_column
      t.integer :amount_column
      t.integer :debit_column
      t.integer :credit_column
      t.datetime :mapped_at
      t.datetime :purged_at
      t.timestamps
    end
    add_index :imports, [ :user_id, :signature, :mapped_at ]

    create_table :import_rows do |t|
      t.references :import, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.integer :position, null: false
      t.text :cells, null: false
    end
    add_index :import_rows, [ :import_id, :position ], unique: true
  end
end
