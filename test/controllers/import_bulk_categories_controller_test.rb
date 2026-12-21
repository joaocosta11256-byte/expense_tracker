require "test_helper"

class ImportBulkCategoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
    body = (1..120).map { |i| "2026-03-02,Bakery #{i},-1.00\n" }.join
    @import = mapped_import("Date,Description,Amount\n" + body + "2026-03-05,Gift,20.00\n2026-03-05,Local Market,-2.00\n2026-03-05,Skipped,-3.00\n")
    row(123).update!(skipped: true)
  end

  def mapped_import(text, user: @user)
    import = Import.from_upload(user, uploaded(text))
    assert import.update_mapping(number_format: "us", date_column: 0, description_column: 1, amount_column: 2)
    Import.find(import.id)
  end

  def row(number) = ImportRow.find_by!(import_id: @import.id, position: number)

  def apply(category, import: @import) = post(import_bulk_category_path(import), params: { category_id: category })

  test "one category goes to every uncategorised row of its kind, on every page" do
    apply categories(:food).id

    assert_redirected_to import_path(@import)
    assert_equal "Category applied to 120 rows.", flash[:notice]
    assert_equal 120, @import.rows.where(category_id: categories(:food).id).count
    assert_equal [ nil, nil, nil ], [ 121, 122, 123 ].map { row(_1).category_id }, "income, ruled and skipped rows are left alone"
  end
  test "another user's category or import is a 404 and nothing changes" do
    apply categories(:rent).id
    assert_response :not_found
    theirs = mapped_import("Date,Description,Amount\n2026-03-02,Bakery,-1.00\n", user: users(:two))
    apply categories(:food).id, import: theirs
    assert_response :not_found
    assert_equal 0, ImportRow.where.not(category_id: nil).count
  end
end
