# Compares what a user spent in a month with the average of their own recent months.
class SpendingInsights
  BASELINE_MONTHS = 3
  MIN_BASELINE_MONTHS = 2
  MIN_INCREASE = 10
  MIN_INCREASE_PERCENTAGE = 20
  MAX_INCREASES = 3
  MONTH_FORMAT = /\A\d{4}-(0[1-9]|1[0-2])\z/

  Increase = Data.define(:category, :spent, :average) do
    def difference = spent - average
    def percentage = SpendingInsights.percentage_change(average, spent)
  end

  Forecast = Data.define(:spent, :average_rest, :recorded_rest) do
    def recorded? = recorded_rest > average_rest
    def rest = [ average_rest, recorded_rest ].max
    def total = spent + rest
  end

  # nil from zero: there is nothing to take a percentage of
  def self.percentage_change(from, to)
    ((to - from) / from * 100).round unless from.zero?
  end

  attr_reader :month

  def initialize(user, month_param, today: Date.current)
    @user = user
    @today = today
    @month = month_param.to_s.match?(MONTH_FORMAT) ? Date.strptime(month_param.to_s, "%Y-%m") : today.beginning_of_month
  end

  def month_param = month.strftime("%Y-%m")

  def future? = month > @today

  # Still under way, so only its days up to today are compared
  def partial?
    month == @today.beginning_of_month && @today != month.end_of_month
  end

  def period = same_days_of(month)

  def spent = total(period)

  # The months before with any expense: one without is more likely unrecorded than free. The month of the
  # first entry is left out unless it starts on the 1st, since its beginning is missing.
  def baseline_months
    @baseline_months ||= BASELINE_MONTHS.downto(1).map { |n| month << n }.select do |candidate|
      first_entry_on && first_entry_on <= candidate && total(candidate.all_month).positive?
    end
  end

  def comparable? = baseline_months.size >= MIN_BASELINE_MONTHS

  def average
    average_of(baseline_months.map { |month| total(same_days_of(month)) }) if comparable?
  end

  def difference
    spent - average if comparable?
  end

  def percentage
    self.class.percentage_change(average, spent) if comparable?
  end

  # The categories furthest above their average, in euros
  def increases
    return [] unless comparable?

    @increases ||= begin
      before = baseline_months.map { |month| totals_by_category(same_days_of(month)) }
      rises = totals_by_category(period).filter_map do |category_id, spent|
        average = average_of(before.map { |totals| totals.fetch(category_id, 0) })
        [ category_id, spent, average ] if rise?(average, spent)
      end
      rises = rises.max_by(MAX_INCREASES) { |_, spent, average| spent - average }
      categories = @user.categories.where(id: rises.map(&:first)).index_by(&:id)
      rises.map { |id, spent, average| Increase.new(category: categories.fetch(id), spent: spent, average: average) }
    end
  end

  # What was spent so far plus what is usually spent after this day. Multiplying the daily average would
  # count a rent paid on the 1st again for every day left.
  def forecast
    return unless partial? && comparable?

    @forecast ||= Forecast.new(spent: spent, recorded_rest: total(days_after(month)),
      average_rest: average_of(baseline_months.map { |month| total(days_after(month)) }))
  end

  def unusual_expenses
    @unusual_expenses ||= UnusualExpenses.new(@user, period)
  end

  # recurring_on outlives the recurring entry, so deleting one doesn't rewrite past months
  def recurring_spent
    @recurring_spent ||= expenses.where(date: period).where.not(recurring_on: nil).sum(:amount).round(2)
  end

  # Rounded down, so 99.9% doesn't read as everything
  def recurring_percentage
    (recurring_spent / spent * 100).floor unless spent.zero?
  end

  private
    def expenses
      @user.entries.where(categories: { kind: "expense" })
    end

    # { [category_id, date] => amount } for the month and the ones it is compared with
    def daily_totals
      @daily_totals ||= expenses.where(date: (month << BASELINE_MONTHS)..month.end_of_month).group(:category_id, :date).sum(:amount)
    end

    def total(dates) = totals_by_category(dates).values.sum(BigDecimal(0))

    # Rounded because SQLite adds decimals up as floats
    def totals_by_category(dates)
      @totals_by_category ||= {}
      @totals_by_category[dates] ||= daily_totals.each_with_object(Hash.new(BigDecimal(0))) do |((category_id, date), amount), totals|
        totals[category_id] += amount if dates.cover?(date)
      end.transform_values { |amount| amount.round(2) }
    end

    def average_of(amounts)
      (amounts.sum(BigDecimal(0)) / amounts.size).round(2)
    end

    def rise?(average, spent)
      spent - average >= MIN_INCREASE && spent * 100 >= average * (100 + MIN_INCREASE_PERCENTAGE)
    end

    def same_days_of(month)
      partial? ? month..[ month + (@today.day - 1), month.end_of_month ].min : month.all_month
    end

    def days_after(month) = same_days_of(month).last.next_day..month.end_of_month

    def first_entry_on
      @first_entry_on ||= @user.entries.minimum(:date)
    end
end
