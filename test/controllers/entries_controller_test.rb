require "test_helper"

class EntriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @entry = entries(:groceries)
    sign_in_as users(:one)
  end

  test "should get index" do
    get entries_url
    assert_response :success
  end

  test "should get new" do
    get new_entry_url
    assert_response :success
    assert_select "select#entry_category_id option[value='']", "Choose a category"
  end

  test "should create entry" do
    assert_difference("Entry.count") do
      post entries_url, params: { entry: { amount: @entry.amount, category_id: @entry.category_id, date: @entry.date, description: @entry.description } }
    end

    assert_redirected_to entry_url(Entry.last)
  end

  test "should show entry" do
    get entry_url(@entry)
    assert_response :success
  end

  test "should get edit" do
    get edit_entry_url(@entry)
    assert_response :success
  end

  test "should update entry" do
    patch entry_url(@entry), params: { entry: { amount: @entry.amount, category_id: @entry.category_id, date: @entry.date, description: @entry.description } }
    assert_redirected_to entry_url(@entry)
  end

  test "should destroy entry" do
    assert_difference("Entry.count", -1) do
      delete entry_url(@entry)
    end

    assert_redirected_to entries_url
  end

  test "index responds to csv with all entries" do
    get entries_url(format: :csv)
    assert_response :success
    assert_equal "text/csv", response.media_type
    assert_includes response.headers["Content-Disposition"], "entries.csv"
    assert_match "date,description,category,kind,amount", response.body
    assert_match "Groceries", response.body
    assert_match "Paycheck", response.body
  end

  test "index filters entries by month param" do
    get entries_url(month: 1.month.ago.strftime("%Y-%m"))
    assert_response :success
    assert_match "Paycheck", response.body
    refute_match "Groceries", response.body
  end

  test "csv export respects month filter and names file after month" do
    month = 1.month.ago.strftime("%Y-%m")
    get entries_url(format: :csv, month: month)
    assert_response :success
    assert_match "Paycheck", response.body
    refute_match "Groceries", response.body
    assert_includes response.headers["Content-Disposition"], "entries-#{month}.csv"
  end

  test "index shows formatted currency and category name" do
    get entries_url
    assert_match "25.50 €", response.body
    assert_match "Food", response.body
  end

  test "redirects to sign in when not authenticated" do
    sign_out
    get entries_url
    assert_redirected_to new_session_url
  end

  test "index and csv only include the current user's entries" do
    get entries_url
    refute_match "Landlord", response.body

    get entries_url(format: :csv)
    refute_match "Landlord", response.body
  end

  test "another user's entry is not found" do
    other = entries(:landlord)

    get entry_url(other)
    assert_response :not_found

    get edit_entry_url(other)
    assert_response :not_found

    patch entry_url(other), params: { entry: { description: "Hijacked" } }
    assert_response :not_found
    assert_equal "Landlord", other.reload.description

    assert_no_difference("Entry.count") { delete entry_url(other) }
    assert_response :not_found
  end

  test "cannot create an entry in another user's category" do
    assert_no_difference("Entry.count") do
      post entries_url, params: { entry: { amount: 10, date: Date.current, description: "Sneaky", category_id: categories(:rent).id } }
    end
    assert_response :unprocessable_content
  end

  test "cannot move an entry into another user's category" do
    patch entry_url(@entry), params: { entry: { category_id: categories(:rent).id } }
    assert_response :unprocessable_content
    assert_equal categories(:food), @entry.reload.category
  end

  test "update without category_id keeps the current category" do
    patch entry_url(@entry), params: { entry: { description: "Weekly shop" } }
    assert_redirected_to entry_url(@entry)
    assert_equal categories(:food), @entry.reload.category
  end

  test "new entry form only lists the current user's categories" do
    get new_entry_url
    assert_select "select#entry_category_id option", text: "Food"
    assert_select "select#entry_category_id option", text: "Rent", count: 0
  end

  test "JSON requests are scoped to the current user" do
    get entry_url(entries(:landlord), format: :json)
    assert_response :not_found

    assert_no_difference("Entry.count") do
      post entries_url(format: :json), params: { entry: { amount: 10, date: Date.current, description: "Sneaky", category_id: categories(:rent).id } }
    end
    assert_response :unprocessable_content
  end
end
