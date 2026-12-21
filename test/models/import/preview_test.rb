require "test_helper"

class Import::PreviewTest < ActiveSupport::TestCase
  setup { @user = users(:one) }

  def preview(content, rules: @user.categorization_rules.ordered.includes(:category).to_a, **mapping)
    import = Import.from_upload(@user, uploaded(content))
    attrs = { number_format: "us", date_column: 0, description_column: 1, amount_column: 2 }.merge(mapping)
    assert import.update_mapping(attrs), import.errors.full_messages.inspect
    Import::Preview.new(import, rules: rules)
  end

  test "a negative amount is an expense and a positive one an income, with the category from the rules" do
    result = preview("Date,Description,Amount\n2026-03-02,Local Market,-45.30\n2026-03-05,March payroll,1250.00\n")
    market, payroll = result.rows

    assert_equal [ 1, Date.new(2026, 3, 2), "Local Market", BigDecimal("-45.30"), "expense", categories(:food), :ready, nil ],
                 [ market.number, market.date, market.description, market.amount, market.kind, market.category, market.status, market.error ]
    assert_equal [ "income", categories(:salary), :ready ], [ payroll.kind, payroll.category, payroll.status ]
    assert_equal({ ready: 2, needs_category: 0, error: 0 }, result.counts)
  end

  test "a row without a rule needs a category" do
    row = preview("Date,Description,Amount\n2026-03-02,Corner bakery,-3.50\n").rows.first
    assert_equal [ :needs_category, "expense", nil ], [ row.status, row.kind, row.category ]
  end

  test "a rule whose category has the other kind is an error" do
    row = preview("Date,Description,Amount\n2026-03-02,Market refund,12.00\n").rows.first
    assert_equal :error, row.status
    assert_equal "expense", categories(:food).kind
    assert_equal "income", row.kind
    assert_equal "The rule's category is not an income category.", row.error
  end

  test "bad dates, amounts and descriptions are row errors with fixed messages" do
    result = preview("Date,Description,Amount\n31/02/2026,A,1.00\n2026-03-02,,1.00\n2026-03-02,B,abc\n2026-03-02,C,0.00\n2026-03-02,D,100000000.00\n2026-03-02,E,\n")
    assert_equal [ "Unrecognised date.", "The description is empty.", "Unrecognised amount.", "The amount is zero.", "The amount is too large.", "Unrecognised amount." ],
                 result.rows.map(&:error)
    assert_equal [ :error ] * 6, result.rows.map(&:status)
    assert_equal({ ready: 0, needs_category: 0, error: 6 }, result.counts)
  end

  test "errors never carry the cell's text" do
    result = preview("Date,Description,Amount\nSECRET-DATE,SECRET-TEXT,SECRET-AMOUNT\n")
    assert_no_match(/SECRET/, result.rows.first.error)
  end

  test "debit and credit columns" do
    result = preview("Date,Description,Debit,Credit\n2026-03-02,Local Market,45.30,\n2026-03-05,March payroll,,1250.00\n2026-03-06,Both,1.00,2.00\n2026-03-07,Neither,,\n",
                     amount_column: nil, debit_column: 2, credit_column: 3)
    assert_equal [ BigDecimal("-45.30"), BigDecimal("1250.00") ], result.rows.first(2).map(&:amount)
    assert_equal [ :ready, :ready, :error, :error ], result.rows.map(&:status)
  end

  test "the number format is read per file" do
    eu = preview("Date;Description;Amount\n02/03/2026;Local Market;-1.234,56\n", number_format: "eu")
    assert_equal BigDecimal("-1234.56"), eu.rows.first.amount
    wrong = preview("Date,Description,Amount\n2026-03-02,Local Market,\"-1.234,56\"\n")
    assert_equal :error, wrong.rows.first.status
  end

  test "rules are matched ignoring case and accents, first rule wins" do
    result = preview("Date,Description,Amount\n2026-03-02,LOCAL MARKET Café,-5.00\n")
    assert_equal categories(:food), result.rows.first.category
  end

  test "only the given rules are used" do
    result = preview("Date,Description,Amount\n2026-03-02,Local Market,-5.00\n", rules: [])
    assert_equal :needs_category, result.rows.first.status
  end

  test "problems lists rows that need attention and the preview can be limited" do
    content = "Date,Description,Amount\n" + (1..5).map { |i| "2026-03-0#{i},Local Market,-1.00\n" }.join + "2026-03-06,Bakery,-1.00\n"
    result = preview(content)
    assert_equal 6, result.rows.size
    assert_equal [ 6 ], result.problems.map(&:number)
    assert_equal [ 1, 2 ], result.rows(limit: 2).map(&:number)
  end

  test "does not touch the database beyond the stored rows and never writes entries" do
    assert_no_difference("Entry.count") { preview("Date,Description,Amount\n2026-03-02,Local Market,-5.00\n").rows }
  end
end
