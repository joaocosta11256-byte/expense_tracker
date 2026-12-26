require "test_helper"

class Import::PreviewTest < ActiveSupport::TestCase
  setup { @user = users(:one) }

  def preview(content, rules: @user.categorization_rules.ordered.includes(:category).to_a, rows: {}, **mapping)
    import = Import.from_upload(@user, uploaded(content))
    attrs = { number_format: "us", date_column: 0, description_column: 1, amount_column: 2 }.merge(mapping)
    assert import.update_mapping(attrs), import.errors.full_messages.inspect
    rows.each { |number, state| import.rows[import.header_row + number].update!(state) }
    Import::Preview.new(import.reload, rules: rules, categories: @user.categories.to_a)
  end

  test "a negative amount is an expense and a positive one an income, with the category from the rules" do
    result = preview("Date,Description,Amount\n2026-03-02,Local Market,-45.30\n2026-03-05,March payroll,1250.00\n")
    market, payroll = result.rows

    assert_equal [ 1, Date.new(2026, 3, 2), "Local Market", BigDecimal("-45.30"), "expense", categories(:food), :ready, nil ],
                 [ market.number, market.date, market.description, market.amount, market.kind, market.category, market.status, market.error ]
    assert_equal [ "income", categories(:salary), :ready ], [ payroll.kind, payroll.category, payroll.status ]
    assert_equal({ ready: 2, needs_category: 0, error: 0, skipped: 0, duplicate: 0, recurring: 0, recorded: 0 }, result.counts)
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
    assert_equal({ ready: 0, needs_category: 0, error: 6, skipped: 0, duplicate: 0, recurring: 0, recorded: 0 }, result.counts)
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
  test "a skipped row is left out, whatever else it says" do
    result = preview("Date,Description,Amount\n2026-03-02,Local Market,-1.00\n2026-03-02,A,abc\n", rows: { 1 => { skipped: true }, 2 => { skipped: true } })
    assert_equal [ :skipped, :skipped ], result.rows.map(&:status)
    assert_equal 2, result.counts[:skipped]
    assert_empty result.problems
  end

  test "a correction replaces the file's value, so a broken row becomes ready" do
    row = preview("Date,Description,Amount\n31/02/2026,,abc\n",
                  rows: { 1 => { correction: { "date" => "2026-03-02", "description" => "Local Market", "amount" => "-12.5" } } }).rows.first
    assert_equal [ :ready, Date.new(2026, 3, 2), "Local Market", BigDecimal("-12.5"), "expense", nil ],
                 [ row.status, row.date, row.description, row.amount, row.kind, row.error ]
  end

  test "a correction is encrypted in the database" do
    preview("Date,Description,Amount\n2026-03-02,A,-1.00\n", rows: { 1 => { correction: { "description" => "ZZ-SECRET" } } })
    raw = ActiveRecord::Base.connection.select_values("SELECT correction FROM import_rows WHERE correction IS NOT NULL")
    assert_equal 1, raw.size
    assert_no_match "ZZ-SECRET", raw.first
  end

  test "a chosen category wins over the rule and is used when there is no rule" do
    other = @user.categories.create!(name: "Eating out", kind: "expense")
    result = preview("Date,Description,Amount\n2026-03-02,Local Market,-1.00\n2026-03-02,Bakery,-1.00\n",
                     rows: { 1 => { category_id: other.id }, 2 => { category_id: other.id } })
    assert_equal [ [ :ready, other ], [ :ready, other ] ], result.rows.map { |row| [ row.status, row.category ] }
  end

  test "choosing a category resolves a rule of the other kind, and a chosen one of the wrong kind is an error" do
    content = "Date,Description,Amount\n2026-03-02,Market refund,12.00\n2026-03-02,Bakery,-1.00\n"
    result = preview(content, rows: { 1 => { category_id: categories(:salary).id }, 2 => { category_id: categories(:salary).id } })
    assert_equal [ :ready, :error ], result.rows.map(&:status)
    assert_equal "The chosen category is not an expense category.", result.rows.second.error
  end

  test "a category id of another user never resolves" do
    row = preview("Date,Description,Amount\n2026-03-02,Bakery,-1.00\n", rows: { 1 => { category_id: categories(:rent).id } }).rows.first
    assert_equal [ :needs_category, nil ], [ row.status, row.category ]
  end

  test "a description over 255 characters is a row error, not cut short" do
    result = preview("Date,Description,Amount\n2026-03-02,#{'a' * 255},-1.00\n2026-03-02,#{'a' * 256},-1.00\n")
    assert_equal [ :needs_category, :error ], result.rows.map(&:status)
    assert_equal "The description is longer than 255 characters.", result.rows.second.error
    assert_equal 256, result.rows.second.description.length
  end

  test "the digest changes with anything that would be written, and only then" do
    content = "Date,Description,Amount\n2026-03-02,Local Market,-1.00\n2026-03-02,Bakery,-1.00\n"
    import = Import.from_upload(@user, uploaded(content))
    import.update_mapping(number_format: "us", date_column: 0, description_column: 1, amount_column: 2)
    digest = -> { Import::Preview.new(import.reload, rules: @user.categorization_rules.ordered.includes(:category).to_a, categories: @user.categories.reload.to_a).digest }

    first = digest.call
    assert_equal first, digest.call
    import.rows[2].update!(correction: { "description" => "Other bakery" })
    assert_equal first, digest.call, "a row that stays out does not count"
    import.rows[1].update!(correction: { "amount" => "-2.00" })
    second = digest.call
    assert_not_equal first, second
    categorization_rules(:market).update!(category: @user.categories.create!(name: "Other", kind: "expense"))
    assert_not_equal second, digest.call
  end
  test "line breaks inside a description become spaces, in the preview and in the file's values" do
    result = preview("Date,Description,Amount\n2026-03-02,\"Line one\r\nLine two\",-1.00\n")
    row = result.rows.first
    assert_equal "Line one Line two", row.description
    assert_equal "Line one Line two", result.file_values(row.record)["description"]
  end
end
