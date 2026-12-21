class CreateCategorizationRules < ActiveRecord::Migration[8.1]
  def change
    create_table :categorization_rules do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :category, null: false, foreign_key: true
      t.string :pattern, null: false
      t.string :normalized_pattern, null: false
      t.integer :position, null: false
      t.timestamps
    end
    add_index :categorization_rules, [ :user_id, :position ]
    add_index :categorization_rules, [ :user_id, :normalized_pattern ], unique: true
  end
end
