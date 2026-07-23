require "test_helper"

class DashboardControllerTest < ActionDispatch::IntegrationTest
  test "should get index" do
    get root_url
    assert_response :success
  end

  test "index defaults to current month" do
    get root_url
    # a entry de despesa do mês atual (Groceries/Food) entra no gráfico
    assert_match "Food", response.body
  end

  test "index filters by month param" do
    get root_url(month: 1.month.ago.strftime("%Y-%m"))
    assert_response :success
    # no mês anterior não há despesas (só a receita Paycheck) — gráfico sem "Food"
    refute_match "Food", response.body
  end
end
