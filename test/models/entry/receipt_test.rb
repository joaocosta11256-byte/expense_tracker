require "test_helper"

class Entry::ReceiptTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @entry = entries(:groceries) }

  test "accepts JPEG, PNG, WebP and PDF and records the type found in the content" do
    { "receipt.jpg" => "image/jpeg", "receipt.png" => "image/png", "receipt.webp" => "image/webp", "receipt.pdf" => "application/pdf" }.each do |name, type|
      Entry::Receipt.attach(@entry, receipt_upload(name, type: "application/octet-stream", as: "no-extension"))

      assert_equal type, @entry.reload.receipt.content_type
      assert_equal type, Marcel::MimeType.for(@entry.receipt.download)
    end
  end

  test "accepts a receipt for an entry saved with more than two decimals" do
    @entry.update_columns(amount: "0.001")
    Entry::Receipt.attach(@entry.reload, receipt_upload("receipt.pdf"))

    assert_predicate @entry.reload.receipt, :attached?
  end

  test "accepts a receipt for an entry saved with a date out of range" do
    @entry.update_columns(date: "0026-03-05")
    Entry::Receipt.attach(@entry.reload, receipt_upload("receipt.pdf"))

    assert_predicate @entry.reload.receipt, :attached?
  end

  test "the content decides the type, not the name or the browser's header" do
    Entry::Receipt.attach(@entry, receipt_upload("receipt.pdf", type: "image/png", as: "photo.png"))

    assert_equal "application/pdf", @entry.reload.receipt.content_type
    assert_equal "receipt.pdf", @entry.receipt.filename.to_s
  end

  test "rejects content that is not an accepted type, whatever it claims to be" do
    { "random bytes" => "just some text", "HTML" => "<!DOCTYPE html><script>alert(1)</script>",
      "SVG" => %(<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>), "GIF" => "GIF89a\x01\x00\x01\x00" }.each do |label, content|
      [ [ "receipt.png", "image/png" ], [ "receipt.pdf", "application/pdf" ] ].each do |name, type|
        error = assert_raises(Entry::Receipt::Error, "#{label} as #{type}") { Entry::Receipt.attach(@entry, receipt_bytes(content, name: name, type: type)) }
        assert_equal "Choose a JPEG, PNG, WebP or PDF file.", error.message
      end
    end
    assert_not @entry.reload.receipt.attached?
  end

  test "rejects anything that is not an uploaded file, including another blob's signed id" do
    signed_id = attach_receipt(entries(:landlord)).blob.signed_id

    [ nil, "", signed_id, { "io" => "x" } ].each do |value|
      assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, value) }
    end
    assert_not @entry.reload.receipt.attached?
  end

  test "accepts exactly 10 MB and rejects one byte more" do
    pdf = file_fixture("receipts/receipt.pdf").binread
    padded = ->(size) { receipt_bytes(pdf + "\0".b * (size - pdf.bytesize)) }

    error = assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, padded.(10.megabytes + 1)) }
    assert_equal "The file is larger than 10 MB.", error.message

    Entry::Receipt.attach(@entry, padded.(10.megabytes))
    assert_equal 10.megabytes, @entry.reload.receipt.byte_size
  end

  test "rejects an empty file" do
    assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, receipt_bytes("")) }
  end

  test "the original file name is not stored" do
    Entry::Receipt.attach(@entry, receipt_upload("receipt.png", as: "maria-silva-nif.png"))

    assert_no_match "maria", @entry.reload.receipt.blob.attributes.to_s
  end

  test "a new receipt replaces the old one and its file" do
    attach_receipt(@entry, "receipt.png")
    old_key = @entry.receipt.key

    perform_enqueued_jobs { Entry::Receipt.attach(@entry, receipt_upload("receipt.pdf")) }

    assert_equal "application/pdf", @entry.reload.receipt.content_type
    assert_equal 1, ActiveStorage::Attachment.where(record: @entry).count
    assert_not ActiveStorage::Blob.service.exist?(old_key)
    assert_equal [ @entry.receipt.key ], stored_files.map { |file| file.basename.to_s }
  end

  test "a rejected file leaves the current receipt alone" do
    attach_receipt(@entry, "receipt.pdf")

    assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, receipt_bytes("nope")) }
    assert_equal file_fixture("receipts/receipt.pdf").binread, @entry.reload.receipt.download
  end

  test "a failed write keeps the current receipt and leaves nothing behind" do
    attach_receipt(@entry, "receipt.pdf")
    service = ActiveStorage::Blob.service
    service.define_singleton_method(:upload) do |key, io, **|
      super(key, io)
      raise Errno::ENOSPC
    end

    assert_no_enqueued_jobs do
      assert_raises(Errno::ENOSPC) { Entry::Receipt.attach(@entry, receipt_upload("receipt.png")) }
    end
    assert_equal file_fixture("receipts/receipt.pdf").binread, @entry.reload.receipt.download
    assert_equal 1, ActiveStorage::Blob.count
    assert_equal [ @entry.receipt.key ], stored_files.map { |file| file.basename.to_s }
  ensure
    service.singleton_class.remove_method(:upload)
  end

  test "an entry that can't be saved gets no receipt and leaves nothing behind" do
    @entry.update_columns(description: "")

    assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, receipt_upload) }
    assert_not @entry.reload.receipt.attached?
    assert_equal 0, ActiveStorage::Blob.count
    assert_empty stored_files
  end

  test "deleting the entry deletes the receipt's file" do
    attach_receipt(@entry)

    perform_enqueued_jobs { @entry.destroy! }

    assert_empty stored_files
    assert_equal 0, ActiveStorage::Blob.count
  end

  test "deleting the entry deletes the thumbnail too" do
    attach_receipt(@entry).variant(:thumbnail).processed
    assert_equal 2, stored_files.size

    # The first job deletes the receipt and enqueues the one for its thumbnail
    perform_enqueued_jobs { @entry.destroy! }

    assert_empty stored_files
    assert_equal 0, ActiveStorage::Blob.count
  end

  test "deleting the category deletes its entries' receipt files" do
    attach_receipt(@entry)

    perform_enqueued_jobs { @entry.category.destroy! }

    assert_empty stored_files
    assert_equal 0, ActiveStorage::Blob.count
  end
end
