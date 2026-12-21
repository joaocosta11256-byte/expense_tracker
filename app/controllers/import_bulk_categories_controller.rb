# "Apply to all uncategorised": one category for every row of its kind that no rule or choice covers
class ImportBulkCategoriesController < ApplicationController
  include ImportReview

  def create
    category = Current.user.categories.find(params.expect(:category_id))

    with_mapped_import do
      ids = @import.preview.rows.filter_map { |row| row.record.id if row.status == :needs_category && row.kind == category.kind }
      @import.rows.where(id: ids).update_all(category_id: category.id)
      back_to_preview(notice: "Category applied to #{helpers.pluralize(ids.size, 'row')}.")
    end
  end
end
