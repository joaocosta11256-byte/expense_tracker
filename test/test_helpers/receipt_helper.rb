# Uploads for the receipt tests. The files in test/fixtures/files/receipts are invented.
module ReceiptHelper
  def receipt_upload(name = "receipt.png", type: "image/png", as: name)
    receipt_bytes(file_fixture("receipts/#{name}").binread, name: as, type: type)
  end

  def receipt_bytes(content, name: "receipt.png", type: "image/png")
    tempfile = Tempfile.new([ "upload", File.extname(name) ], binmode: true)
    tempfile.write(content.b)
    tempfile.rewind
    ActionDispatch::Http::UploadedFile.new(tempfile: tempfile, filename: name, type: type)
  end

  def attach_receipt(entry, name = "receipt.png")
    Entry::Receipt.attach(entry, receipt_upload(name))
    entry.reload.receipt
  end

  def stored_files
    root = Pathname(ActiveStorage::Blob.service.root)
    root.glob("**/*").select(&:file?)
  end
end

ActiveSupport.on_load(:active_support_test_case) { include ReceiptHelper }
