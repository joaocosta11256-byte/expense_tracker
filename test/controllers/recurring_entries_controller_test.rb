require "test_helper"

class RecurringEntriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @recurring_entry = recurring_entries(:gym)
    sign_in_as users(:one)
  end

  test "index only lists the current user's recurring entries" do
    get recurring_entries_url
    assert_response :success
    assert_match "Gym", response.body
    refute_match "Office", response.body
  end

  test "should get new and edit" do
    get new_recurring_entry_url
    assert_response :success
    get edit_recurring_entry_url(@recurring_entry)
    assert_response :success
  end

  test "creating one that starts today posts its first entry right away" do
    assert_difference [ "RecurringEntry.count", "users(:one).entries.count" ], 1 do
      post recurring_entries_url, params: { recurring_entry: valid_params }
    end
    assert_redirected_to recurring_entries_url
  end

  test "invalid data shows the form again" do
    assert_no_difference("RecurringEntry.count") do
      post recurring_entries_url, params: { recurring_entry: valid_params.merge(amount: "") }
    end
    assert_response :unprocessable_content
  end

  test "an amount with more than two decimals is refused instead of rounded" do
    assert_no_difference("RecurringEntry.count") do
      post recurring_entries_url, params: { recurring_entry: valid_params.merge(amount: "12.345") }
    end
    assert_response :unprocessable_content
    assert_match "Amount must have at most two decimals", response.body
  end

  test "a start date out of range is refused" do
    assert_no_difference("RecurringEntry.count") do
      post recurring_entries_url, params: { recurring_entry: valid_params.merge(starts_on: "0026-03-05") }
    end
    assert_response :unprocessable_content
    assert_match "Starts on must be greater than or equal to 1970-01-01", response.body
  end

  test "can be paused" do
    patch recurring_entry_url(@recurring_entry), params: { recurring_entry: { active: "0" } }
    assert_redirected_to recurring_entries_url
    assert_not @recurring_entry.reload.active?
  end

  test "can be deleted" do
    assert_difference("RecurringEntry.count", -1) { delete recurring_entry_url(@recurring_entry) }
    assert_redirected_to recurring_entries_url
  end

  test "another user's category is rejected" do
    assert_no_difference("RecurringEntry.count") do
      post recurring_entries_url, params: { recurring_entry: valid_params.merge(category_id: categories(:rent).id) }
    end
    assert_response :unprocessable_content

    patch recurring_entry_url(@recurring_entry), params: { recurring_entry: { category_id: categories(:rent).id } }
    assert_response :unprocessable_content
    assert_equal categories(:food), @recurring_entry.reload.category
  end

  test "another user's recurring entry is not found" do
    other = recurring_entries(:office)

    get edit_recurring_entry_url(other)
    assert_response :not_found

    patch recurring_entry_url(other), params: { recurring_entry: { description: "Hijacked" } }
    assert_response :not_found
    assert_equal "Office", other.reload.description

    assert_no_difference("RecurringEntry.count") { delete recurring_entry_url(other) }
    assert_response :not_found
  end

  test "the schedule's internal dates cannot be mass-assigned" do
    patch recurring_entry_url(@recurring_entry), params: { recurring_entry: { description: "Pool", next_due_on: "2020-01-01" } }
    assert_equal Date.current + 10, @recurring_entry.reload.next_due_on
  end

  test "redirects to sign in when not authenticated" do
    sign_out
    get recurring_entries_url
    assert_redirected_to new_session_url
  end

  private
    def valid_params
      { amount: "12.50", description: "Streaming", frequency: "monthly", starts_on: Date.current, category_id: categories(:food).id, active: "1" }
    end
end
