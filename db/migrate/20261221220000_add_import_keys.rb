class AddImportKeys < ActiveRecord::Migration[8.1]
  def change
    # Identical purchases share a key and are told apart by their number
    add_column :entries, :import_key, :string
    add_column :entries, :import_occurrence, :integer
    add_index :entries, [ :import_key, :import_occurrence ], unique: true

    # The warning the user chose to ignore, so that choice never covers a different one
    add_column :import_rows, :included_flag, :string
  end
end
