# Expenses well above what a user normally pays in the same category. Measured against the median because,
# unlike the average, one huge expense in the past hardly moves it.
class SpendingInsights::UnusualExpenses
  include Enumerable

  HISTORY_MONTHS = 6
  MIN_HISTORY = 5
  MIN_AMOUNT = 20
  MIN_TIMES = 3
  MAX_LISTED = 5

  Unusual = Data.define(:entry, :median) do
    # Rounded down, so 2.96 times doesn't read as 3
    def times = (entry.amount / median).floor(1)
  end

  def initialize(user, period)
    @user = user
    @period = period
  end

  def each(&) = unusual.each(&)

  def enough_history? = medians.any?

  private
    def unusual
      @unusual ||= begin
        candidates = expenses.where(date: @period, category_id: medians.keys, amount: MIN_AMOUNT..).pluck(:id, :category_id, :amount)
        candidates.select! { |_, category_id, amount| amount >= medians[category_id] * MIN_TIMES }
        top = candidates.max_by(MAX_LISTED) { |_, category_id, amount| amount - medians[category_id] }
        entries = @user.entries.includes(:category).where(id: top.map(&:first)).index_by(&:id)
        top.map { |id, category_id, _| Unusual.new(entry: entries.fetch(id), median: medians[category_id]) }
      end
    end

    # { category_id => median }, only for categories with enough expenses to have a meaningful one
    def medians
      @medians ||= begin
        month = @period.first
        amounts = expenses.where(date: (month << HISTORY_MONTHS)...month).pluck(:category_id, :amount).group_by(&:first)
        amounts.select { |_, rows| rows.size >= MIN_HISTORY }.transform_values { |rows| median(rows.map(&:last)) }
      end
    end

    # Recurring entries are expected, whatever their amount
    def expenses
      @user.entries.where(categories: { kind: "expense" }, recurring_on: nil)
    end

    def median(amounts)
      sorted = amounts.sort
      (sorted[(sorted.size - 1) / 2] + sorted[sorted.size / 2]) / 2
    end
end
