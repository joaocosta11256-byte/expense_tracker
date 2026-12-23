require "application_system_test_case"

class DeleteConfirmationTest < ApplicationSystemTestCase
  setup { sign_in_through_form(users(:one)) }

  test "confirming deletes an entry row in place and shows our dialog, not the browser's" do
    click_on "Entries"
    mark_page
    row = "turbo-frame#entry_#{entries(:groceries).id}"

    within(row) { click_on "Destroy" }

    within "dialog[open]" do
      assert_text "Delete this entry?"
      assert_text %(Delete "Groceries")
      assert_equal "Cancel", evaluate_script("document.activeElement.textContent").strip
      click_on "Delete"
    end

    assert_no_selector row
    assert_no_selector "dialog[open]"
    assert page_not_reloaded?
  end

  test "cancelling keeps the entry" do
    click_on "Entries"
    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Destroy" }

    within("dialog[open]") { click_on "Cancel" }

    assert_no_selector "dialog[open]"
    assert_selector "turbo-frame#entry_#{entries(:groceries).id}"
    assert_predicate Entry.where(id: entries(:groceries).id), :exists?
  end

  test "Esc keeps the entry and the dialog can be used again" do
    click_on "Entries"
    row = "turbo-frame#entry_#{entries(:groceries).id}"
    within(row) { click_on "Destroy" }
    assert_selector "dialog[open]"

    find("dialog[open]").send_keys(:escape)
    assert_no_selector "dialog[open]"
    assert_selector row

    within(row) { click_on "Destroy" }
    within("dialog[open]") { click_on "Delete" }
    assert_no_selector row
  end

  test "a category dialog says what goes with it" do
    click_on "Categories"
    food = find("#categories div", text: "Food", match: :first)
    within(food) { click_on "Destroy" }

    within "dialog[open]" do
      assert_text "Delete this category?"
      assert_text %(Delete "Food"? This also deletes its 1 entry, 1 recurring entry, and 1 rule. This can't be undone.)
      click_on "Cancel"
    end
  end

  test "clicking the backdrop cancels" do
    click_on "Entries"
    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Destroy" }
    assert_selector "dialog[open]"

    execute_script("document.querySelector('dialog[open]').click()")

    assert_no_selector "dialog[open]"
    assert_selector "turbo-frame#entry_#{entries(:groceries).id}"
  end

  test "the dialog works again after navigating to another page" do
    click_on "Entries"
    assert_selector "h1", text: "Entries"
    click_on "Categories"
    assert_selector "h1", text: "Categories"
    click_on "Entries"
    assert_selector "h1", text: "Entries"
    # Turbo shows its cached copy first, and a dialog opened there goes away with it
    assert_no_selector "html[data-turbo-preview]"

    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Destroy" }

    assert_selector "dialog[open]"
  end

  test "text from the user is shown as text, never as markup" do
    entries(:groceries).update!(description: "<img src=x onerror=\"document.title='pwned'\">")
    click_on "Entries"

    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Destroy" }

    within "dialog[open]" do
      assert_text "<img src=x onerror="
      assert_no_selector "img"
    end
    assert_not_equal "pwned", title
  end

  test "deleting a goal's deposit asks first" do
    visit savings_goal_path(savings_goals(:holiday))

    within("#savings_contribution_#{savings_contributions(:holiday_first).id}") { click_on "Delete" }
    within("dialog[open]") do
      assert_text "Delete this deposit?"
      click_on "Delete"
    end

    assert_no_selector "#savings_contribution_#{savings_contributions(:holiday_first).id}"
  end
end
