# The numbers behind the dashboard for one user and month, shared by the page and the quick entry streams.
class Dashboard
  attr_reader :month

  def initialize(user, month)
    @user = user
    @month = month.presence || Date.current.strftime("%Y-%m")
  end

  def expenses_by_category
    expenses.group("categories.name").sum(:amount)
  end

  def expenses_by_day
    expenses.group_by_day(:date).sum(:amount)
  end

  def budget_categories
    @user.categories.where(kind: "expense").where.not(budget_limit: nil).order(:name)
  end

  private
    def expenses
      @user.entries.in_month(month).joins(:category).where(categories: { kind: "expense" })
    end
end
