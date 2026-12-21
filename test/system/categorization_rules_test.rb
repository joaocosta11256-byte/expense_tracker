require "application_system_test_case"

class CategorizationRulesTest < ApplicationSystemTestCase
  setup do
    sign_in_through_form(users(:one))
    click_on "Rules"
  end

  test "creating a rule adds it at the end of the list" do
    click_on "New rule"
    fill_in "Description contains", with: "Pão Quente"
    select "Food", from: "Category"
    click_on "Create Categorization rule"

    assert_text "Rule was successfully created."
    assert_equal [ "market", "payroll", "Pão Quente" ], rule_patterns
  end

  test "moving a rule down changes the order" do
    within("#categorization_rule_#{categorization_rules(:market).id}") { click_on "Move down" }

    assert_selector "#categorization_rules > div:first-child", text: "payroll"
    assert_equal [ "payroll", "market" ], rule_patterns
    within("#categorization_rule_#{categorization_rules(:payroll).id}") { assert_button "Move up", disabled: true }
  end

  test "deleting a rule asks first" do
    rule = "#categorization_rule_#{categorization_rules(:market).id}"

    within(rule) { click_on "Delete" }
    within "dialog[open]" do
      assert_text "Delete this rule?"
      assert_text %(Delete the rule for "market" (Food)?)
      click_on "Cancel"
    end
    assert_selector rule

    within(rule) { click_on "Delete" }
    within("dialog[open]") { click_on "Delete" }
    assert_text "Rule was successfully deleted."
    assert_no_selector rule
  end

  private
    def rule_patterns
      all("#categorization_rules p.font-semibold").map { |p| p.text[/"(.*)"/, 1] }
    end
end
