class DashboardController < ApplicationController
  def index
    @month = params[:month].presence || Date.current.strftime("%Y-%m")
    expenses = Current.user.entries.in_month(@month).joins(:category).where(categories: { kind: "expense" })
    @expenses_by_category = expenses.group("categories.name").sum(:amount)
    @expenses_by_day = expenses.group_by_day(:date).sum(:amount)
    @budget_categories = Current.user.categories.where(kind: "expense").where.not(budget_limit: nil).order(:name)
  end
end
