require "test_helper"

class EntriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @entry = entries(:groceries)
  end

  test "should get index" do
    get entries_url
    assert_response :success
  end

  test "should get new" do
    get new_entry_url
    assert_response :success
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
end
