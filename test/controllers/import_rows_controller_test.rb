require "test_helper"

class ImportRowsControllerTest < ActionDispatch::IntegrationTest
  CSV_TEXT = "Date,Description,Amount\n2026-03-02,Local Market,-45.30\n2026-03-05,March payroll,1250.00\n2026-03-06,Corner bakery,-3.50\n"

  setup do
    @user = users(:one)
    sign_in_as @user
    @import = mapped_import
  end

  def mapped_import(text = CSV_TEXT, user: @user)
    import = Import.from_upload(user, uploaded(text))
    assert import.update_mapping(number_format: "us", date_column: 0, description_column: 1, amount_column: 2)
    Import.find(import.id)
  end

  def row(number, import = @import) = ImportRow.find_by!(import_id: import.id, position: number)

  def choose(number, attributes, import: @import, **query)
    patch import_row_path(import, row(number, import), **query), params: { row: attributes }
  end

  test "a category can be chosen for a row and taken back" do
    choose 3, { category_id: categories(:food).id }, page: 2, only: "problems"
    assert_redirected_to import_path(@import, page: 2, only: "problems")
    assert_equal 303, response.status
    assert_equal categories(:food).id, row(3).category_id

    choose 3, { category_id: "" }
    assert_redirected_to import_path(@import)
    assert_nil row(3).category_id
  end
  test "another user's category is a 404 and a category of the other kind is refused" do
    choose 3, { category_id: categories(:rent).id }
    assert_response :not_found
    choose 3, { category_id: categories(:salary).id }
    assert_redirected_to import_path(@import)
    assert_equal "Choose an expense category for this row.", flash[:alert]
    assert_nil row(3).category_id
  end

  test "a row can be skipped and included again" do
    choose 1, { skipped: true }
    assert row(1).skipped?
    choose 1, { skipped: false }
    assert_not row(1).skipped?
  end

  test "a row can be corrected, and bad values show the form again" do
    get edit_import_row_path(@import, row(3), page: 2)
    assert_response :success
    assert_select "input[name='correction[description]'][value=?]", "Corner bakery"
    assert_select "input[name='correction[amount]'][inputmode=decimal][value=?]", "-3.5"
    assert_select "input[name='correction[date]'][value=?]", "2026-03-06"

    patch import_row_path(@import, row(3), page: 2), params: { mapping: @import.mapping_version, correction: { date: "2026-03-07", amount: "0", description: "Bakery" } }
    assert_response :unprocessable_content
    assert_select "#error_explanation", text: /Amount must not be zero/
    assert_nil row(3).correction

    patch import_row_path(@import, row(3), page: 2), params: { mapping: @import.mapping_version, correction: { date: "2026-03-07", amount: "-4,20", description: "Corner bakery" } }
    assert_redirected_to import_path(@import, page: 2)
    assert_equal({ "date" => "2026-03-07", "amount" => "-4.2" }, row(3).correction)
  end

  test "another user's import or row, and the lines above the data, are a 404 for both actions" do
    theirs = mapped_import(user: users(:two))
    [ [ theirs, row(1, theirs) ], [ @import, row(1, theirs) ], [ @import, row(0) ] ].each do |import, target|
      get edit_import_row_path(import, target)
      assert_response :not_found
      patch import_row_path(import, target), params: { row: { skipped: true } }
      assert_response :not_found
      patch import_row_path(import, target), params: { mapping: import.mapping_version, correction: { description: "x" } }
      assert_response :not_found
    end
    assert_equal [ false ] * 8, ImportRow.order(:id).pluck(:skipped)
    assert_equal [ nil ] * 8, ImportRow.order(:id).map(&:correction)
  end

  test "rows need a signed-in user, a live import and chosen columns" do
    unmapped = Import.from_upload(@user, uploaded(CSV_TEXT))
    get edit_import_row_path(unmapped, row(1, unmapped))
    assert_redirected_to import_path(unmapped)
    choose 1, { skipped: true }, import: unmapped
    assert_redirected_to import_path(unmapped)
    assert_not row(1, unmapped).skipped?

    @import.update_columns(created_at: 25.hours.ago)
    choose 1, { skipped: true }
    assert_response :not_found

    sign_out
    choose 1, { skipped: true }
    assert_redirected_to new_session_path
    assert_not row(1).skipped?
  end

  test "only the choice and correction fields can be set" do
    other = mapped_import(user: users(:two))
    choose 1, { skipped: true, import_id: other.id, position: 9, cells: [ "x" ] }
    assert_equal [ @import.id, 1 ], [ row(1).import_id, row(1).position ]
    assert_equal "Local Market", row(1).cells[1]

    [ { row: "x" }, {}, { correction: "x" } ].each do |params|
      patch import_row_path(@import, row(1)), params: params
      assert_response :bad_request, params.inspect
    end
  end
  test "an expired or purged import shows no row to correct" do
    { created_at: 25.hours.ago, purged_at: Time.current }.each do |column, value|
      import = mapped_import
      import.update_columns(column => value)
      get edit_import_row_path(import, row(1, import))
      assert_response :not_found, column.to_s
    end
  end

  test "a correction form opened before the columns changed saves nothing" do
    get edit_import_row_path(@import, row(1))
    seen = css_select("input[name=mapping]").first&.[]("value")
    assert @import.update_mapping(number_format: "eu", date_column: 0, description_column: 1, amount_column: 2)

    patch import_row_path(@import, row(1)), params: { mapping: seen, correction: { description: "Local Market", amount: "-45.3" } }
    assert_redirected_to import_path(@import)
    assert_equal "The columns changed since you opened that row. Correct it again.", flash[:alert]
    assert_nil row(1).correction
  end
  test "a row like an entry typed in by hand can be included and left out again" do
    choose 1, { included_flag: "recorded" }
    assert_equal "recorded", row(1).included_flag
    choose 1, { included_flag: "" }
    assert_nil row(1).included_flag
  end

  test "a row left out by default can be included and left out again" do
    choose 1, { included_flag: "duplicate" }
    assert_equal "duplicate", row(1).included_flag
    choose 1, { included_flag: "" }
    assert_nil row(1).included_flag
    choose 1, { included_flag: "anything" }
    assert_nil row(1).included_flag
  end
end
