class ImportRowsController < ApplicationController
  include ImportReview

  def edit
    return redirect_to(@import, alert: "Choose the columns first.") unless @import.mapped?

    @row = @import.data_rows.find(params.expect(:id))
    file = @import.preview.file_values(@row)
    values = file.merge(@row.correction || {})
    @row.assign_attributes(values)
  end

  def update
    with_mapped_import do
      @row = @import.data_rows.find(params.expect(:id))
      params.key?(:correction) ? save_correction : save_choice
    end
  end

  private
    def save_correction
      typed = params.expect(correction: [ :date, :amount, :description ])
      return back_to_preview(alert: "The columns changed since you opened that row. Correct it again.") unless params[:mapping] == @import.mapping_version

      return back_to_preview if @row.correct(typed, file: @import.preview.file_values(@row))

      render :edit, status: :unprocessable_content
    end

    def save_choice
      choice = params.expect(row: [ :category_id, :skipped, :included_flag ])
      if choice.key?(:category_id)
        category = Current.user.categories.find(choice[:category_id]) if choice[:category_id].present?
        kind = @import.preview.row_for(@row).kind
        return back_to_preview(alert: "Choose #{kind == 'income' ? 'an income' : 'an expense'} category for this row.") if category && category.kind != kind

        @row.category = category
      end
      @row.skipped = choice[:skipped] == "true" if choice.key?(:skipped)
      @row.included_flag = choice[:included_flag].presence_in(%w[ duplicate recurring recorded ]) if choice.key?(:included_flag)
      @row.save!
      back_to_preview
    end
end
