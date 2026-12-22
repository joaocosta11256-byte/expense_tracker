module InsightsHelper
  # "from 1 to 22 December 2026", or "in November 2026" for a whole month
  def insights_period(insights)
    month = insights.month.strftime("%B %Y")
    return "in #{month}" unless insights.partial?

    last_day = insights.period.last.day
    last_day == 1 ? "on 1 #{month}" : "from 1 to #{last_day} #{month}"
  end

  # What the averages are taken over: "the same days of October 2026 and November 2026"
  def insights_baseline(insights)
    months = insights_baseline_months(insights)
    insights.partial? ? "the same days of #{months}" : months
  end

  def insights_baseline_months(insights)
    insights.baseline_months.map { |month| month.strftime("%B %Y") }.to_sentence
  end

  # Follows an amount, so it starts with a space; empty when there is no percentage
  def insights_percentage(percentage)
    return if percentage.nil?

    percentage.zero? ? " (less than 1%)" : " (#{percentage.abs}%)"
  end

  def insights_missing_history
    "Comparing needs expenses in at least #{SpendingInsights::MIN_BASELINE_MONTHS} of the #{SpendingInsights::BASELINE_MONTHS} months before. " \
      "The month of your first entry only counts if it starts on the 1st."
  end
end
