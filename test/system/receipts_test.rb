require "application_system_test_case"

class ReceiptsTest < ApplicationSystemTestCase
  test "attaching, viewing, replacing and removing a receipt" do
    sign_in_through_form(users(:one))
    click_on "Entries"
    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Show" }

    attach_file "File", file_fixture("receipts/receipt.png")
    click_on "Attach receipt"
    assert_text "Receipt attached."

    receipt_window = window_opened_by { click_on "View receipt" }
    within_window(receipt_window) do
      assert_selector "img"
      assert_operator evaluate_script("document.images[0].naturalWidth"), :>, 0
      receipt_window.close
    end

    attach_file "File", file_fixture("receipts/receipt.pdf")
    click_on "Replace receipt"
    assert_text "PDF"

    click_on "Remove receipt"
    within("dialog[open]") do
      assert_text "Delete this receipt?"
      click_on "Delete"
    end
    assert_text "Receipt removed."
    assert_no_link "View receipt"
    assert_button "Attach receipt"
  end

  test "a file of the wrong type is explained on the entry page" do
    sign_in_through_form(users(:one))
    click_on "Entries"
    within("turbo-frame#entry_#{entries(:groceries).id}") { click_on "Show" }

    attach_file "File", file_fixture("statements/tab_us_numbers.csv")
    click_on "Attach receipt"

    assert_text "Choose a JPEG, PNG, WebP or PDF file."
  end
end
