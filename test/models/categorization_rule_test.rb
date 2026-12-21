require "test_helper"

class CategorizationRuleTest < ActiveSupport::TestCase
  test "normalize ignores case, accents, and extra or non-breaking spaces" do
    assert_equal "pao de acucar", CategorizationRule.normalize("  PÃO  de\u00A0Açúcar ")
    assert_equal "strasse", CategorizationRule.normalize("Straße")
    assert_equal "", CategorizationRule.normalize("\u0301")
  end

  test "the normalized pattern is stored and refreshed with the pattern" do
    rule = users(:one).categorization_rules.create!(pattern: "  Café ", category: categories(:food))
    assert_equal "Café", rule.pattern
    assert_equal "cafe", rule.normalized_pattern

    rule.update!(pattern: "Pastelaria")
    assert_equal "pastelaria", rule.normalized_pattern
  end

  test "a new rule goes to the end of the user's list" do
    last = users(:one).categorization_rules.maximum(:position)
    rule = users(:one).categorization_rules.create!(pattern: "New", category: categories(:food))
    assert_equal last + 1, rule.position
  end

  test "pattern is required, at most 100 characters, and not only marks" do
    assert_not build(pattern: "  ").valid?
    marks_only = build(pattern: "\u0301")
    assert_not marks_only.valid?
    assert_equal [ "needs more than accents or spaces" ], marks_only.errors[:pattern]
    assert_not build(pattern: "a" * 101).valid?
    assert build(pattern: "a" * 100).valid?
  end

  test "a pattern is unique per user once normalized" do
    duplicate = build(pattern: "MARKET")
    assert_not duplicate.valid?
    assert_equal [ "is already used by another rule" ], duplicate.errors[:pattern]
    assert_not build(pattern: "  mãrket").valid?
    other = users(:two).categorization_rules.new(pattern: "market", category: categories(:rent))
    assert other.valid?
  end

  test "the category must belong to the same user" do
    rule = build(pattern: "Elsewhere", category: categories(:rent))
    assert_not rule.valid?
    assert_includes rule.errors[:category], "must be one of your categories"
  end

  test "a user can have at most 200 rules" do
    user = users(:one)
    (200 - user.categorization_rules.count).times { |i| user.categorization_rules.create!(pattern: "bulk #{i}", category: categories(:food)) }
    assert_not build(pattern: "one too many").valid?
  end

  test "deleting a category deletes its rules" do
    assert_difference("CategorizationRule.count", -1) { categories(:salary).destroy! }
  end

  test "category_for returns the category of the first rule by position that is contained in the description" do
    rules = users(:one).categorization_rules.ordered.to_a
    assert_equal categories(:food), CategorizationRule.category_for("CARD PAYMENT SUPERMERCADO MARKET 123", rules)
    assert_equal categories(:salary), CategorizationRule.category_for("Pagamento ORDENADO payroll", rules)
  end

  test "category_for ignores accents and case on both sides" do
    rules = [ users(:one).categorization_rules.create!(pattern: "Pão", category: categories(:food)) ]
    assert_equal categories(:food), CategorizationRule.category_for("compra PAO quente", rules)
  end

  test "the first rule by position wins, a tie going to the lower id" do
    food, salary = categories(:food), categories(:salary)
    low = users(:one).categorization_rules.create!(pattern: "shared", category: food)
    high = users(:one).categorization_rules.create!(pattern: "shared word", category: salary)
    assert_equal food, CategorizationRule.category_for("a shared word", users(:one).categorization_rules.ordered.to_a)

    high.update_columns(position: low.position)
    assert_equal food, CategorizationRule.category_for("a shared word", users(:one).categorization_rules.ordered.to_a)
    high.update_columns(position: low.position - 1)
    assert_equal salary, CategorizationRule.category_for("a shared word", users(:one).categorization_rules.ordered.to_a)
  end

  test "category_for returns nil when nothing matches or the description is blank" do
    rules = users(:one).categorization_rules.ordered.to_a
    assert_nil CategorizationRule.category_for("Something else", rules)
    assert_nil CategorizationRule.category_for("", rules)
    assert_nil CategorizationRule.category_for(nil, rules)
    assert_nil CategorizationRule.category_for("market", [])
  end

  test "category_for copes with a description holding invalid or binary bytes" do
    rules = users(:one).categorization_rules.ordered.to_a
    assert_equal categories(:food), CategorizationRule.category_for("pay \xFF market".dup.force_encoding("UTF-8"), rules)
    assert_equal categories(:food), CategorizationRule.category_for("pay market \xC3".b, rules)
  end

  test "a pattern is plain text, never a regex or a LIKE wildcard" do
    rules = [ users(:one).categorization_rules.create!(pattern: "a.c%", category: categories(:food)) ]
    assert_nil CategorizationRule.category_for("abcd", rules)
    assert_nil CategorizationRule.category_for("a.cd", rules)
    assert_equal categories(:food), CategorizationRule.category_for("pay a.c% now", rules)
  end

  private
    def build(pattern:, category: categories(:food))
      users(:one).categorization_rules.new(pattern: pattern, category: category)
    end
end
