# When a savings goal would be reached at the recent pace, and the pace its target date asks for.
class SavingsProjection
  PACE_MONTHS = 3
  MAX_MONTHS = 1200

  attr_reader :goal

  def initialize(goal, today: Date.current)
    @goal = goal
    @today = today
  end

  def saved
    @saved ||= goal.saved_amount
  end

  def remaining
    [ goal.target_amount - saved, 0 ].max
  end

  def reached?
    remaining.zero?
  end

  # Rounded down, so 99.9% doesn't read as done
  def percentage
    (saved / goal.target_amount * 100).floor.clamp(0, 100)
  end

  # Average of the last three months, or of the months started since the first contribution if fewer:
  # three monthly deposits fit in two elapsed months, so dividing by elapsed time would overstate it.
  # The starting amount is left out: it says nothing about how fast money comes in.
  def monthly_pace
    @monthly_pace ||= begin
      contributions = goal.contributions.select(&:persisted?)
      recent = contributions.select { |contribution| contribution.date > @today << PACE_MONTHS }
      months_started = recent.any? ? months_between(contributions.map(&:date).min, @today).floor + 1 : 1
      recent.sum(&:amount).to_r / [ months_started, PACE_MONTHS ].min
    end
  end

  # nil when reached, or when the pace would never get there (or not within a century)
  def projected_date
    return if reached? || !monthly_pace.positive?

    months = remaining.to_r / monthly_pace
    return if months > MAX_MONTHS

    anchor = @today >> months.floor
    anchor + ((months % 1) * ((@today >> months.floor + 1) - anchor)).ceil
  end

  def on_track?
    goal.target_date.present? && projected_date.present? && projected_date <= goal.target_date
  end

  def overdue?
    !reached? && goal.target_date.present? && goal.target_date < @today
  end

  def due_within_a_month?
    goal.target_date.present? && !overdue? && months_between(@today, goal.target_date) < 1
  end

  def required_monthly
    return if reached? || overdue? || goal.target_date.nil?

    remaining.to_r / [ months_between(@today, goal.target_date), 1 ].max
  end

  private
    # Whole calendar months plus the fraction of the next one
    def months_between(from, to)
      whole = (to.year * 12 + to.month) - (from.year * 12 + from.month)
      whole -= 1 if from >> whole > to
      anchor = from >> whole
      whole + (to - anchor) / ((from >> whole + 1) - anchor)
    end
end
