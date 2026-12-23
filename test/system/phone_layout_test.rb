require "application_system_test_case"

class PhoneLayoutTest < ApplicationSystemTestCase
  WIDTHS = [ 360, 390 ]

  setup { sign_in_through_form(users(:one)) }
  # The browser is shared with the tests that run after this one
  teardown { page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride") }

  test "the entries page fits" do
    visit entries_url
    assert_fits_a_phone "Entries", links: [ "Export CSV", "New entry" ]
  end

  test "the recurring entries page fits" do
    visit recurring_entries_url
    assert_fits_a_phone "Recurring entries", links: [ "New recurring entry" ]
  end

  test "the savings goals page fits" do
    visit savings_goals_url
    assert_fits_a_phone "Savings goals", links: [ "New goal" ]
  end

  test "the import page fits, with the preview scrolling inside its own box" do
    users(:one).categories.create!(name: "Household maintenance and repairs, garden and pool", kind: "expense")
    visit new_import_url
    attach_file "CSV file", file_fixture("statements/utf8_bom_signed.csv").to_s
    click_on "Upload"
    click_on "Show preview"
    assert_selector "#preview tbody tr", count: 3
    assert_fits_a_phone "Check the columns", links: [ "All imports" ]
    assert find("#preview .overflow-x-auto").evaluate_script("this.scrollWidth > this.clientWidth"), "the table is cut off instead of scrolling"
  end

  private
    def assert_fits_a_phone(title, links:)
      assert_selector "h1", text: title

      WIDTHS.each do |width|
        # Chrome doesn't make its window this narrow
        page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 800, deviceScaleFactor: 1, mobile: false)
        assert_equal width, evaluate_script("window.innerWidth")

        visible = evaluate_script("document.documentElement.clientWidth")
        assert_operator evaluate_script("document.documentElement.scrollWidth"), :<=, visible, "#{title} scrolls sideways at #{width}px"
        links.each do |link|
          box = find("main").find_link(link, exact: true).rect
          assert_operator box.x + box.width, :<=, visible, "#{link} leaves the screen at #{width}px"
          assert_operator box.height, :<, 60, "#{link} takes more than one line at #{width}px"
        end
      end
    end
end
