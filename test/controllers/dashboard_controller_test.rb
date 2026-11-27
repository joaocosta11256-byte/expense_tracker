require "test_helper"

class DashboardControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "should get index" do
    get root_url
    assert_response :success
  end

  test "layout links the compiled tailwind stylesheet" do
    get root_url
    assert_select "head link[rel=stylesheet][href*=?]", "tailwind"
  end

  test "index defaults to current month" do
    get root_url
    # This month's expense entry (Groceries/Food) shows up in the chart
    assert_match "Food", response.body
  end

  test "index filters by month param" do
    get root_url(month: 1.month.ago.strftime("%Y-%m"))
    assert_response :success
    # Last month only has income (Paycheck), so the chart has no "Food"
    refute_match "Food", response.body
  end

  test "index shows the chart and budget headings in English" do
    categories(:food).update!(budget_limit: 100)
    get root_url
    assert_select "h2", "Expenses by category"
    assert_select "h2", "Expenses by day"
    assert_select "h2", "Budgets"
  end

  test "index shows budget progress for categories with a limit" do
    categories(:food).update!(budget_limit: 100)
    get root_url
    assert_response :success
    assert_match "26%", response.body
  end

  test "index warns when a budget is close to its limit" do
    categories(:food).update!(budget_limit: 30)
    get root_url
    assert_select "p", "Close to the budget limit."
  end

  test "index warns when a budget is exceeded" do
    categories(:food).update!(budget_limit: 20)
    get root_url
    assert_select "p", "Over budget!"
  end

  test "only shows the current user's expenses and budgets" do
    categories(:rent).update!(budget_limit: 1000)
    get root_url
    refute_match "Rent", response.body
  end

  test "redirects to sign in when not authenticated" do
    sign_out
    get root_url
    assert_redirected_to new_session_url
  end
end
