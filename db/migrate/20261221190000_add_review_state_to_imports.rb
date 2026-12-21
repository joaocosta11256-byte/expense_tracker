class AddReviewStateToImports < ActiveRecord::Migration[8.1]
  def change
    add_reference :import_rows, :category, foreign_key: { on_delete: :nullify }
    add_column :import_rows, :skipped, :boolean, null: false, default: false
    add_column :import_rows, :correction, :text

    add_column :imports, :confirmed_at, :datetime
    add_column :imports, :entries_count, :integer
  end
end
