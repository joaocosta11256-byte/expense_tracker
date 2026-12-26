# The numbers behind the dashboard for one user and month, shared by the page and the quick entry streams.
class Dashboard
  CategoryTotal = Data.define(:id, :name, :color, :total)
  Budget = Data.define(:name, :limit, :spent) do
    def percentage = (spent / limit * 100).round
  end

  attr_reader :month

  def initialize(user, month)
    @user = user
    @month = month.presence || Date.current.strftime("%Y-%m")
  end

  def expenses_by_category
    @expenses_by_category ||= expenses.group("categories.id", "categories.name", "categories.color").sum(:amount)
      .map { |(id, name, color), total| CategoryTotal.new(id: id, name: name, color: color, total: total) }
      .sort_by { |category| [ -category.total, category.name ] }
  end

  def expenses_by_day
    expenses.group_by_day(:date).sum(:amount)
  end

  def budgets
    spent = expenses_by_category.to_h { |category| [ category.id, category.total ] }
    @user.categories.where(kind: "expense").where.not(budget_limit: nil).order(:name)
      .map { |category| Budget.new(name: category.name, limit: category.budget_limit, spent: spent.fetch(category.id, 0)) }
  end

  private
    def expenses
      @user.entries.in_month(month).joins(:category).where(categories: { kind: "expense" })
    end
end
