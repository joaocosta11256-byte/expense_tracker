class CategorizationRulesController < ApplicationController
  before_action :set_rule, only: %i[ edit update destroy ]

  def index
    @rules = Current.user.categorization_rules.ordered.includes(:category)
  end

  def new
    @rule = Current.user.categorization_rules.build
  end

  def edit
  end

  def create
    @rule = Current.user.categorization_rules.build(rule_params)

    if @rule.save
      redirect_to categorization_rules_path, notice: "Rule was successfully created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @rule.update(rule_params)
      redirect_to categorization_rules_path, notice: "Rule was successfully updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @rule.destroy!
    redirect_to categorization_rules_path, notice: "Rule was successfully deleted.", status: :see_other
  end

  private
    def set_rule
      @rule = Current.user.categorization_rules.find(params.expect(:id))
    end

    # A category_id that isn't the user's resolves to nil and fails validation
    def rule_params
      params.expect(categorization_rule: [ :pattern, :category_id ]).tap do |attrs|
        attrs[:category] = Current.user.categories.find_by(id: attrs.delete(:category_id)) if attrs.key?(:category_id)
      end
    end
end
