require "test_helper"

class SavingsProjectionTest < ActiveSupport::TestCase
  setup { travel_to Time.zone.local(2027, 4, 15, 12) }

  test "the pace is the average of the last three months" do
    projection = project(target: 2000, "2026-12-01" => 900, "2027-01-20" => 200, "2027-02-20" => 250, "2027-04-01" => 300)

    assert_equal 250, projection.monthly_pace
    assert_equal 350, projection.remaining
  end

  test "withdrawals lower the pace" do
    assert_equal 50, project(target: 2000, "2026-12-01" => 900, "2027-02-20" => 250, "2027-04-01" => -100).monthly_pace
  end

  test "a steady monthly saver sees what they save each month, on deposit day and the days around it" do
    deposits = { "2027-01-15": 120, "2027-02-15": 120, "2027-03-15": 120, "2027-04-15": 120 }
    assert_equal 120, project(target: 2000, **deposits).monthly_pace
    assert_equal 120, project(target: 2000, **deposits.except(:"2027-01-15")).monthly_pace
    assert_equal 120, project(target: 2000, **deposits.slice(:"2027-03-15", :"2027-04-15")).monthly_pace

    travel_to Time.zone.local(2027, 5, 14, 12)
    assert_equal 120, project(target: 2000, **deposits).monthly_pace
  end

  test "a goal younger than three months averages over the months it has started" do
    assert_equal 100, project(target: 2000, "2027-03-10" => 100, "2027-04-10" => 100).monthly_pace
  end

  test "a goal younger than a month counts as one month" do
    assert_equal 100, project(target: 2000, "2027-04-14" => 100).monthly_pace
  end

  test "the starting amount counts as saved but not towards the pace" do
    projection = project(target: 2000, starting: 1500, "2027-04-14" => 100)

    assert_equal 100, projection.monthly_pace
    assert_equal 400, projection.remaining
    assert_equal Date.new(2027, 8, 15), projection.projected_date
  end

  test "the projected date includes part of a month" do
    # 150 left at 100 a month: 15 May plus half of the 31 days to 15 June
    assert_equal Date.new(2027, 5, 31), project(target: 250, "2027-04-14" => 100).projected_date
  end

  test "there is no projected date without savings in the last three months" do
    projection = project(target: 2000, "2026-12-01" => 900)
    assert_equal 0, projection.monthly_pace
    assert_nil projection.projected_date
    assert_nil project(target: 2000).projected_date
  end

  test "there is no projected date when money is going out, or when it is a century away" do
    assert_nil project(target: 2000, "2026-12-01" => 900, "2027-04-01" => -100).projected_date
    assert_nil project(target: 90_000_000, "2027-04-14" => 0.01).projected_date
  end

  test "on track when the projected date is no later than the target date" do
    on_time = project(target: 500, target_date: "2027-08-15", "2027-04-14" => 100)
    assert_equal Date.new(2027, 8, 15), on_time.projected_date
    assert on_time.on_track?
    assert_equal 100, on_time.required_monthly

    late = project(target: 500, target_date: "2027-06-15", "2027-04-14" => 100)
    assert_not late.on_track?
    assert_equal 200, late.required_monthly
  end

  test "with less than a month left the required amount is what's missing" do
    projection = project(target: 500, target_date: "2027-04-20", "2027-04-14" => 100)
    assert_equal 400, projection.required_monthly
    assert projection.due_within_a_month?
    assert_not project(target: 500, target_date: "2027-05-15").due_within_a_month?
  end

  test "there is no required amount without a target date or once it has passed" do
    assert_nil project(target: 500).required_monthly

    goal = project(target: 500, target_date: "2027-04-16").goal
    projection = SavingsProjection.new(goal, today: Date.new(2027, 4, 17))
    assert_nil projection.required_monthly
    assert projection.overdue?
  end

  test "a reached goal needs nothing more" do
    projection = project(target: 100, target_date: "2027-08-15", "2027-04-14" => 120)

    assert projection.reached?
    assert_equal 0, projection.remaining
    assert_equal 100, projection.percentage
    assert_nil projection.projected_date
    assert_nil projection.required_monthly
  end

  test "the percentage only says 100 when the goal is reached" do
    assert_equal 99, project(target: 1000, "2027-04-14" => 999.99).percentage
  end

  private
    def project(target:, starting: 0, target_date: nil, **contributions)
      goal = users(:one).savings_goals.create!(name: "Goal", target_amount: target, starting_amount: starting, target_date: target_date)
      contributions.each { |date, amount| goal.contributions.create!(date: date.to_s, amount: amount.abs, withdrawal: amount.negative?) }
      SavingsProjection.new(goal.reload)
    end
end
