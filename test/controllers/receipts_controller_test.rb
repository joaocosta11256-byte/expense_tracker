require "test_helper"

class ReceiptsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @entry = entries(:groceries)
    @other = entries(:landlord)
    sign_in_as users(:one)
  end

  test "attaches a receipt" do
    upload @entry

    assert_redirected_to entry_url(@entry)
    assert_equal "Receipt attached.", flash[:notice]
    assert @entry.reload.receipt.attached?
  end

  test "says why a file was not accepted" do
    post entry_receipt_url(@entry), params: { file: Rack::Test::UploadedFile.new(StringIO.new("<html>"), "image/png", original_filename: "photo.png") }
    follow_redirect!

    assert_select "#alert", "Choose a JPEG, PNG, WebP or PDF file."
    assert_not @entry.reload.receipt.attached?
  end

  test "a missing file or a signed id is not accepted" do
    signed_id = attach_receipt(@other).blob.signed_id

    [ {}, { file: signed_id }, { file: { signed_id: signed_id } } ].each do |params|
      post entry_receipt_url(@entry), params: params
      assert_redirected_to entry_url(@entry)
      assert_equal "Choose a JPEG, PNG, WebP or PDF file.", flash[:alert]
    end
    assert_not @entry.reload.receipt.attached?
  end

  test "the entry forms can't attach a receipt" do
    signed_id = attach_receipt(@other).blob.signed_id

    patch entry_url(@entry), params: { entry: { description: "Changed", receipt: signed_id } }

    assert_equal "Changed", @entry.reload.description
    assert_not @entry.receipt.attached?
  end

  test "shows the receipt inline under a neutral name" do
    attach_receipt(@entry)

    get entry_receipt_url(@entry)

    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal file_fixture("receipts/receipt.png").binread, response.body.b
    assert_match(/\Ainline; filename="receipt-#{@entry.date.iso8601}\.png"/, response.headers["Content-Disposition"])
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert_match "no-store", response.headers["Cache-Control"]
    assert_no_match "public", response.headers["Cache-Control"]
  end

  test "downloads the receipt" do
    attach_receipt(@entry, "receipt.pdf")

    get entry_receipt_url(@entry, download: 1)

    assert_equal "application/pdf", response.media_type
    assert_match(/\Aattachment; filename="receipt-#{@entry.date.iso8601}\.pdf"/, response.headers["Content-Disposition"])
  end

  # Also where a sign-in lands when the session expired during an upload
  test "an entry without a receipt goes back to its page" do
    get entry_receipt_url(@entry)

    assert_redirected_to entry_url(@entry)
    assert_equal "This entry has no receipt.", flash[:alert]
  end

  test "a file missing from storage is not found" do
    receipt = attach_receipt(@entry)
    ActiveStorage::Blob.service.delete(receipt.key)
    get entry_receipt_url(@entry)
    assert_response :not_found
  end

  test "removes the receipt and its file" do
    attach_receipt(@entry)

    perform_enqueued_jobs { delete entry_receipt_url(@entry) }

    assert_redirected_to entry_url(@entry)
    assert_equal "Receipt removed.", flash[:notice]
    assert_not @entry.reload.receipt.attached?
    assert_empty stored_files
  end

  test "removing a receipt that is already gone is harmless" do
    delete entry_receipt_url(@entry)
    assert_redirected_to entry_url(@entry)
  end

  test "another user's receipt can't be seen, replaced or removed" do
    attach_receipt(@other)

    get entry_receipt_url(@other)
    assert_response :not_found

    upload @other, "receipt.pdf"
    assert_response :not_found

    delete entry_receipt_url(@other)
    assert_response :not_found
    assert_equal "image/png", @other.reload.receipt.content_type
  end

  test "everything needs a signed-in user" do
    attach_receipt(@entry)
    sign_out

    get entry_receipt_url(@entry)
    assert_redirected_to new_session_url
    upload @entry, "receipt.pdf"
    assert_redirected_to new_session_url
    delete entry_receipt_url(@entry)
    assert_redirected_to new_session_url
    assert_equal "image/png", @entry.reload.receipt.content_type
  end

  test "Active Storage's own routes don't exist, even with valid signed values" do
    blob = attach_receipt(@entry).blob
    key = ActiveStorage.verifier.generate({ key: blob.key, disposition: "inline", content_type: "image/png", service_name: "test" }, purpose: :blob_key)
    token = ActiveStorage.verifier.generate({ key: "abcdefgh", content_type: "text/plain", content_length: 1, checksum: Digest::MD5.base64digest("x"), service_name: "test" }, purpose: :blob_token)
    variation = ActiveStorage::Variation.encode(resize_to_limit: [ 10, 10 ])
    base = "/rails/active_storage"

    [ "blobs/redirect/#{blob.signed_id}/a.png", "blobs/proxy/#{blob.signed_id}/a.png", "blobs/#{blob.signed_id}/a.png", "disk/#{key}/a.png",
      "representations/redirect/#{blob.signed_id}/#{variation}/a.png", "representations/proxy/#{blob.signed_id}/#{variation}/a.png" ].each do |path|
      get "#{base}/#{path}"
      assert_response :not_found, path
    end
    put "#{base}/disk/#{token}", params: "x", headers: { "Content-Type" => "text/plain" }
    assert_response :not_found
    assert_no_difference("ActiveStorage::Blob.count") do
      post "#{base}/direct_uploads", params: { blob: { filename: "a", byte_size: 1, checksum: "x", content_type: "text/plain" } }
    end
    assert_response :not_found
    assert_empty Rails.application.routes.routes.select { |route| route.path.spec.to_s.include?("active_storage") }
  end

  test "limits how often a user can upload" do
    20.times { post entry_receipt_url(@entry) }
    upload @entry

    assert_redirected_to entry_url(@entry)
    assert_equal "Try again later.", flash[:alert]
    assert_not @entry.reload.receipt.attached?
  end

  test "the log has neither the file's name nor its checksum" do
    log = StringIO.new
    logger = ActiveSupport::Logger.new(log)
    Rails.logger.broadcast_to(logger)
    upload @entry, "receipt.png", as: "maria-silva-nif.png"
    get entry_receipt_url(@entry)

    assert_match "ReceiptsController#create", log.string
    assert_match "Sent data receipt-", log.string
    assert_no_match "maria", log.string
    assert_no_match @entry.reload.receipt.checksum, log.string
  ensure
    Rails.logger.stop_broadcasting_to(logger)
  end

  test "the entry page offers the receipt and the list marks it without a query per entry" do
    get entry_url(@entry)
    assert_select "form[action=?][enctype=?]", entry_receipt_path(@entry), "multipart/form-data"
    assert_select "a[href=?]", entry_receipt_path(@entry), count: 0

    attach_receipt(@entry)
    get entry_url(@entry)
    assert_select "a[href=?][data-turbo=false]", entry_receipt_path(@entry), "View receipt"
    assert_select "a[href=?][data-turbo=false]", entry_receipt_path(@entry, download: 1), "Download"

    get entries_url
    assert_select "#entry_#{@entry.id} a[href=?]", entry_receipt_path(@entry), "Receipt"
    queries = capture_queries { get entries_url }
    assert_equal 1, queries.grep(/active_storage_attachments/).size
  end

  private
    def upload(entry, name = "receipt.png", as: name)
      file = Rack::Test::UploadedFile.new(file_fixture("receipts/#{name}"), "image/png", true, original_filename: as)
      post entry_receipt_url(entry), params: { file: file }
    end

    def capture_queries(&block)
      queries = []
      ActiveSupport::Notifications.subscribed(->(*, payload) { queries << payload[:sql] }, "sql.active_record", &block)
      queries
    end
end
