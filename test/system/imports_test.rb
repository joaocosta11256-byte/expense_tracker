require "application_system_test_case"

class ImportsTest < ApplicationSystemTestCase
  setup do
    sign_in_through_form(users(:one))
    click_on "Import"
  end

  def upload_fixture(name)
    click_on "Upload a statement"
    attach_file "CSV file", file_fixture("statements/#{name}").to_s
    click_on "Upload"
    assert_selector "h1", text: "Check the columns"
  end

  test "upload, check the columns and see the preview" do
    upload_fixture "utf8_bom_signed.csv"
    assert_equal "Date", find_field("Date").find("option[selected]").text
    assert_equal "1,234.56 (dot for decimals)", find_field("Number format").find("option[selected]").text

    click_on "Show preview"

    assert_text "Mapping saved."
    assert_selector "#preview tbody tr", count: 3
    assert_text "=1+1 promo"
    assert_selector "#preview_summary", text: "3 need a category"
    assert_equal 0, Entry.where(description: "Coffee, Lisbon").count
  end

  test "a debit and credit file with a preamble is guessed from its headers" do
    upload_fixture "latin1_semicolon_debit_credit.csv"
    assert_equal "Débito", find_field("Debit (money out)").find("option[selected]").text
    assert_equal "1.234,56 (comma for decimals)", find_field("Number format").find("option[selected]").text
  end

  test "the header row can be chosen by hand when the preamble fools the guess" do
    with_csv("Period,x,y\nDate,Description,Amount\n2026-03-02,Coffee,-3.50\n") do |path|
      click_on "Upload a statement"
      attach_file "CSV file", path
      click_on "Upload"
      assert_selector "h1", text: "Check the columns"

      select "Row 2: Date, Description, Amount", from: "Header row"
      click_on "Show preview"

      assert_text "Header row changed"
      assert_equal "Date", find_field("Date").find("option[selected]").text
    end
  end

  test "a refused file explains why and keeps nothing" do
    with_csv("a,b,c\n1,2\n") do |path|
      click_on "Upload a statement"
      attach_file "CSV file", path
      click_on "Upload"
      assert_selector "#alert", text: "A row has the wrong number of columns."
    end
    assert_equal 0, users(:one).imports.count
  end

  test "discarding asks first and deletes the import" do
    upload_fixture "tab_us_numbers.csv"
    click_on "All imports"
    import = users(:one).imports.last

    within("#import_#{import.id}") { click_on "Discard" }
    within "dialog[open]" do
      assert_text "Discard this import?"
      assert_no_text "Grocery"
      click_on "Delete"
    end

    assert_text "Import discarded."
    assert_no_selector "#import_#{import.id}"
    assert_equal 0, users(:one).imports.count
  end

  private
    def with_csv(content)
      Tempfile.create([ "statement", ".csv" ]) do |file|
        file.write(content)
        file.flush
        yield file.path
      end
    end
end
