require "test_helper"

class SavingsContributionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @goal = savings_goals(:holiday)
    sign_in_as users(:one)
  end

  test "adds money" do
    contribute(amount: 25)
    assert_redirected_to savings_goal_url(@goal)
    assert_equal 175, @goal.reload.saved_amount
  end

  test "withdraws money" do
    contribute(amount: 25, withdraw: "1")
    assert_equal 125, @goal.reload.saved_amount
  end

  test "an amount that isn't a positive number is rejected by both buttons and shown as typed" do
    [ "1,000", "25abc", "-25" ].product([ nil, "1" ]).each do |amount, withdraw|
      assert_no_difference("SavingsContribution.count") { contribute(amount: amount, withdraw: withdraw) }
      assert_response :unprocessable_content
      assert_select "input[name='savings_contribution[amount]'][value='#{amount}']"
    end
  end

  test "an amount with more than two decimals is refused by both buttons" do
    [ nil, "1" ].each do |withdraw|
      assert_no_difference("SavingsContribution.count") { contribute(amount: "12.345", withdraw: withdraw) }
      assert_response :unprocessable_content
      assert_match "Amount must have at most two decimals", response.body
    end
  end

  test "a date before 1970 is refused by both buttons" do
    [ nil, "1" ].each do |withdraw|
      assert_no_difference("SavingsContribution.count") { contribute(amount: 5, date: "0026-03-05", withdraw: withdraw) }
      assert_response :unprocessable_content
      assert_match "Date must be greater than or equal to 1970-01-01", response.body
    end
  end

  test "withdrawing more than was saved shows the error and the amount as typed" do
    assert_no_difference("SavingsContribution.count") { contribute(amount: 500, withdraw: "1") }
    assert_response :unprocessable_content
    assert_select "#error_explanation"
    assert_select "input[name='savings_contribution[amount]'][value='500']"
  end

  test "a blank amount shows the form again for both buttons" do
    [ nil, "1" ].each do |withdraw|
      contribute(amount: "", withdraw: withdraw)
      assert_response :unprocessable_content
    end
  end

  test "deletes a contribution" do
    assert_difference("SavingsContribution.count", -1) do
      delete savings_goal_contribution_url(@goal, savings_contributions(:holiday_first))
    end
    assert_redirected_to savings_goal_url(@goal)
  end

  test "deleting money already withdrawn explains why it can't be done" do
    @goal.contributions.create!(withdrawal: true, amount: 120, date: Date.current)

    assert_no_difference("SavingsContribution.count") do
      delete savings_goal_contribution_url(@goal, savings_contributions(:holiday_first))
    end
    follow_redirect!
    assert_select "#alert"
  end

  test "another user's goal and contributions are out of reach" do
    other = savings_goals(:car)

    assert_no_difference("SavingsContribution.count") do
      post savings_goal_contributions_url(other), params: { savings_contribution: { amount: 5, date: Date.current } }
      assert_response :not_found
      delete savings_goal_contribution_url(other, savings_contributions(:car_first))
      assert_response :not_found
      delete savings_goal_contribution_url(@goal, savings_contributions(:car_first))
      assert_response :not_found
    end
  end

  test "requires authentication" do
    sign_out
    assert_no_difference("SavingsContribution.count") { contribute(amount: 5) }
    assert_redirected_to new_session_url
  end

  private
    def contribute(amount:, date: Date.current, withdraw: nil)
      post savings_goal_contributions_url(@goal),
           params: { savings_contribution: { amount: amount, date: date }, withdraw: withdraw }.compact
    end
end
