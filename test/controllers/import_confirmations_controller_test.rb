require "test_helper"

class ImportConfirmationsControllerTest < ActionDispatch::IntegrationTest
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

  def confirm(import = @import, digest: Import.find(import.id).preview.digest)
    post import_confirmation_path(import), params: { digest: digest }
  end

  test "confirming adds the entries and says how many; a second time adds nothing" do
    seen = @import.preview.digest
    assert_difference("@user.entries.count", 2) { confirm digest: seen }
    assert_redirected_to entries_path
    assert_equal 303, response.status
    assert_equal "2 entries added.", flash[:notice]

    assert_no_difference("Entry.count") { post import_confirmation_path(@import), params: { digest: seen } }
    assert_redirected_to entries_path
    assert_equal "This statement was already imported: 2 entries added.", flash[:notice]
  end

  test "the first and the last dates a statement can have are accepted by the entries too" do
    dates = [ Date.new(1970, 1, 1), Date.new(Date.current.year + 1, 12, 31) ]
    import = mapped_import("Date,Description,Amount\n" + dates.map { |date| "#{date},March payroll,10.00\n" }.join)
    import.rows.each { |row| row.update_columns(category_id: categories(:salary).id) }

    assert_difference("@user.entries.count", 2) { confirm import }
    assert_equal dates, @user.entries.where(amount: 10).order(:date).pluck(:date)
  end

  test "another user's, an expired or a signed-out confirmation adds nothing" do
    theirs = mapped_import(user: users(:two))
    assert_no_difference("Entry.count") do
      post import_confirmation_path(theirs), params: { digest: theirs.preview.digest }
      assert_response :not_found
      seen = @import.preview.digest
      @import.update_columns(created_at: 25.hours.ago)
      post import_confirmation_path(@import), params: { digest: seen }
      assert_response :not_found
      sign_out
      post import_confirmation_path(@import), params: { digest: seen }
      assert_redirected_to new_session_path
    end
    assert_nil theirs.reload.confirmed_at
  end

  test "a missing or outdated digest goes back to the preview without writing" do
    [ {}, { digest: "x" }, { digest: [ "x" ] }, { digest: { a: "b" } } ].each do |params|
      assert_no_difference("Entry.count") { post import_confirmation_path(@import), params: params }
      assert_redirected_to import_path(@import), params.inspect
      assert_match "preview changed", flash[:alert]
    end
  end
  test "the preview digest is kept out of the log" do
    seen = @import.preview.digest
    log = Rails.root.join("log/test.log")
    start = File.size(log)
    confirm digest: seen
    assert_no_match seen, File.binread(log, File.size(log) - start, start)
  end
end
