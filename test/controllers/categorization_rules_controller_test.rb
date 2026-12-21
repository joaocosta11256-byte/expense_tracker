require "test_helper"

class CategorizationRulesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @rule = categorization_rules(:market)
    sign_in_as users(:one)
  end

  test "index lists only the current user's rules, in order" do
    get categorization_rules_url
    assert_response :success
    assert_match "market", response.body
    refute_match "landlord", response.body
    assert_operator response.body.index("market"), :<, response.body.index("payroll")
  end

  test "should get new and edit" do
    get new_categorization_rule_url
    assert_response :success
    get edit_categorization_rule_url(@rule)
    assert_response :success
  end

  test "create adds a rule to the end of the list" do
    assert_difference("users(:one).categorization_rules.count", 1) do
      post categorization_rules_url, params: { categorization_rule: { pattern: "Bakery", category_id: categories(:food).id } }
    end
    assert_redirected_to categorization_rules_url
    assert_equal users(:one).categorization_rules.maximum(:position), CategorizationRule.find_by!(pattern: "Bakery").position
  end

  test "invalid data shows the form again" do
    assert_no_difference("CategorizationRule.count") do
      post categorization_rules_url, params: { categorization_rule: { pattern: "", category_id: categories(:food).id } }
    end
    assert_response :unprocessable_content
  end

  test "update changes the pattern and category" do
    patch categorization_rule_url(@rule), params: { categorization_rule: { pattern: "Shop", category_id: categories(:salary).id } }
    assert_redirected_to categorization_rules_url
    assert_equal [ "Shop", categories(:salary) ], [ @rule.reload.pattern, @rule.category ]
  end

  test "destroy deletes the rule" do
    assert_difference("CategorizationRule.count", -1) { delete categorization_rule_url(@rule) }
    assert_redirected_to categorization_rules_url
  end

  test "another user's category is rejected" do
    assert_no_difference("CategorizationRule.count") do
      post categorization_rules_url, params: { categorization_rule: { pattern: "Sneaky", category_id: categories(:rent).id } }
    end
    assert_response :unprocessable_content

    patch categorization_rule_url(@rule), params: { categorization_rule: { category_id: categories(:rent).id } }
    assert_response :unprocessable_content
    assert_equal categories(:food), @rule.reload.category
  end

  test "another user's rule is not found" do
    other = categorization_rules(:landlord)

    get edit_categorization_rule_url(other)
    assert_response :not_found
    patch categorization_rule_url(other), params: { categorization_rule: { pattern: "Hijacked" } }
    assert_response :not_found
    assert_equal "landlord", other.reload.pattern
    assert_no_difference("CategorizationRule.count") { delete categorization_rule_url(other) }
    assert_response :not_found
    patch categorization_rule_position_url(other), params: { direction: "up" }
    assert_response :not_found
  end

  test "position cannot be mass-assigned" do
    position = @rule.position
    patch categorization_rule_url(@rule), params: { categorization_rule: { pattern: "Shop", position: 99 } }
    assert_redirected_to categorization_rules_url
    assert_equal [ "Shop", position ], [ @rule.reload.pattern, @rule.position ]

    post categorization_rules_url, params: { categorization_rule: { pattern: "Mine", category_id: categories(:food).id, position: 0 } }
    assert_equal users(:one).categorization_rules.maximum(:position), CategorizationRule.find_by!(pattern: "Mine").position
  end

  test "user_id cannot be mass-assigned" do
    patch categorization_rule_url(@rule), params: { categorization_rule: { pattern: "Shop", user_id: users(:two).id } }
    assert_equal users(:one), @rule.reload.user

    post categorization_rules_url, params: { categorization_rule: { pattern: "Mine", category_id: categories(:food).id, user_id: users(:two).id } }
    assert_equal users(:one), CategorizationRule.find_by!(pattern: "Mine").user
  end

  test "a rule moves down and up past its neighbour" do
    payroll = categorization_rules(:payroll)

    patch categorization_rule_position_url(@rule), params: { direction: "down" }
    assert_redirected_to categorization_rules_url
    assert_equal [ payroll, @rule ], users(:one).categorization_rules.ordered.to_a

    patch categorization_rule_position_url(@rule), params: { direction: "up" }
    assert_equal [ @rule, payroll ], users(:one).categorization_rules.ordered.to_a
  end

  test "moving past either end changes nothing, and other directions are refused" do
    patch categorization_rule_position_url(@rule), params: { direction: "up" }
    assert_redirected_to categorization_rules_url
    assert_equal categorization_rules(:market), users(:one).categorization_rules.ordered.first

    patch categorization_rule_position_url(@rule), params: { direction: "sideways" }
    assert_response :bad_request
  end

  test "moving a rule never touches another user's rules" do
    before = categorization_rules(:landlord).position
    patch categorization_rule_position_url(categorization_rules(:payroll)), params: { direction: "down" }
    assert_equal before, categorization_rules(:landlord).reload.position
  end

  test "redirects to sign in when not authenticated" do
    sign_out
    get categorization_rules_url
    assert_redirected_to new_session_url
    patch categorization_rule_position_url(@rule), params: { direction: "down" }
    assert_redirected_to new_session_url
  end
end
