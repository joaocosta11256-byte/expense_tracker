class CategoriesController < ApplicationController
  before_action :set_category, only: %i[ show edit update destroy ]

  # GET /categories or /categories.json
  def index
    @categories = Current.user.categories
    @entry_counts = Entry.where(category: @categories).group(:category_id).count
    @receipt_counts = Entry.where(category: @categories).joins(:receipt_attachment).group(:category_id).count
    @recurring_counts = RecurringEntry.where(category: @categories).group(:category_id).count
    @rule_counts = CategorizationRule.where(category: @categories).group(:category_id).count
  end

  # GET /categories/1 or /categories/1.json
  def show
  end

  # GET /categories/new
  def new
    @category = Current.user.categories.build(color: Current.user.categories.next_color)
  end

  # GET /categories/1/edit
  def edit
  end

  # POST /categories or /categories.json
  def create
    @category = Current.user.categories.build(category_params)

    respond_to do |format|
      if @category.save
        format.html { redirect_to @category, notice: "Category was successfully created.", flash: { color_saved: true } }
        format.json { render :show, status: :created, location: @category }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: @category.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /categories/1 or /categories/1.json
  def update
    respond_to do |format|
      if @category.update(category_params)
        format.html do
          redirect_to @category, notice: "Category was successfully updated.", status: :see_other, flash: { color_saved: @category.saved_change_to_color? }
        end
        format.json { render :show, status: :ok, location: @category }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @category.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /categories/1 or /categories/1.json
  def destroy
    @category.destroy!

    respond_to do |format|
      format.html { redirect_to categories_path, notice: "Category was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_category
      @category = Current.user.categories.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def category_params
      params.expect(category: [ :name, :kind, :budget_limit, :color, :custom_color ]).tap do |attrs|
        custom_color = attrs.delete(:custom_color)
        attrs[:color] = custom_color.to_s if attrs[:color] == "other"
      end
    end
end
