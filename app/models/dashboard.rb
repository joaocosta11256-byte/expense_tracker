# The numbers behind the dashboard for one user and month, shared by the page and the quick entry streams.
class Dashboard
  CategoryTotal = Data.define(:name, :color, :total)

  attr_reader :month

  def initialize(user, month)
    @user = user
    @month = month.presence || Date.current.strftime("%Y-%m")
  end

  def expenses_by_category
    @expenses_by_category ||= expenses.group("categories.id", "categories.name", "categories.color").sum(:amount)
      .map { |(_, name, color), total| CategoryTotal.new(name: name, color: color, total: total) }
      .sort_by { |category| [ -category.total, category.name ] }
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
