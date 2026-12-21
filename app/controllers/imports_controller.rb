class ImportsController < ApplicationController
  PREVIEW_ROWS = 100

  rate_limit to: 10, within: 10.minutes, only: :create, by: -> { Current.user.id }, with: -> { redirect_to new_import_path, alert: "Try again later." }
  before_action :set_import, only: %i[ show update destroy ]

  def index
    @imports = Current.user.imports.live.order(created_at: :desc)
  end

  def new
  end

  # Only Statement::Error is rescued: its messages are fixed text, never the file's content.
  def create
    import = Import.from_upload(Current.user, params[:file])
    redirect_to import, notice: "Statement uploaded. Check which column is which."
  rescue Statement::Error => error
    flash.now[:alert] = error.message
    render :new, status: :unprocessable_content
  end

  def show
    load_preview
  end

  def update
    attributes = mapping_params
    header_row = attributes.delete(:header_row)

    if header_row.present? && header_row != @import.header_row.to_s
      if header_row.match?(/\A\d+\z/) && @import.change_header_row(header_row.to_i)
        return redirect_to @import, notice: "Header row changed. Check the columns again.", status: :see_other
      end

      @import.errors.add(:header_row, "is not a valid header row for this file") if @import.errors.empty?
    elsif @import.update_mapping(attributes)
      return redirect_to @import, notice: "Mapping saved.", status: :see_other
    end

    load_preview
    render :show, status: :unprocessable_content
  end

  def destroy
    @import.destroy!
    redirect_to imports_path, notice: "Import discarded.", status: :see_other
  end

  private
    def set_import
      @import = Current.user.imports.live.find(params.expect(:id))
    end

    def mapping_params
      params.expect(import: [ :header_row, :number_format, *Import::COLUMN_FIELDS ])
    end

    # Only a saved, valid mapping gets a preview. The rules are loaded once for the whole file.
    def load_preview
      return unless @import.mapped? && @import.errors.empty?

      @preview = Import::Preview.new(@import, rules: Current.user.categorization_rules.ordered.includes(:category).to_a)
      @problems_only = params[:only] == "problems"
      @shown = @problems_only ? @preview.problems.first(PREVIEW_ROWS) : @preview.rows(limit: PREVIEW_ROWS)
    end
end
