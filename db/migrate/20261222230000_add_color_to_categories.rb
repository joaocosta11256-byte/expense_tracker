class AddColorToCategories < ActiveRecord::Migration[8.1]
  # A copy, so this keeps working if the suggested colours change
  COLORS = %w[ #00549C #9C780C #8A72F4 #900078 #249C78 #B40000 #006C48 #D854B4 #6C48CC #9C5478 #3090CC #E46060 ].freeze

  def up
    add_column :categories, :color, :string

    select_rows("SELECT user_id, id FROM categories ORDER BY id").group_by(&:first).each_value do |categories|
      categories.each_with_index do |(_, id), index|
        execute "UPDATE categories SET color = #{quote(COLORS[index % COLORS.size])} WHERE id = #{quote(id)}"
      end
    end
  end

  def down
    # remove_column rebuilds the table in SQLite, which clears the category of the rows in pending imports
    execute "ALTER TABLE categories DROP COLUMN color"
  end
end
