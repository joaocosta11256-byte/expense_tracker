class DashboardController < ApplicationController
  def index
    @expenses_by_category = Entry.joins(:category).where(categories: { kind: 'expense' }).group('categories.name').sum(:amount)
  end
end
