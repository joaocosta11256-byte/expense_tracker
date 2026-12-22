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

  # A PNG that is only a header: enough to claim a size, with no pixels to decode
  def png_claiming(width, height)
    header = "IHDR" + [ width, height, 8, 2, 0, 0, 0 ].pack("NNCCCCC")
    data = "IDAT" + Zlib.deflate("")
    "\x89PNG\r\n\x1A\n".b + [ header, data, "IEND" ].map { |chunk| [ chunk.bytesize - 4 ].pack("N") + chunk.b + [ Zlib.crc32(chunk) ].pack("N") }.join
  end

  def attach_receipt(entry, name = "receipt.png")
    Entry::Receipt.attach(entry, receipt_upload(name))
    entry.reload.receipt
  end

  # What a failed load leaves behind: Active Storage has no transformer and most of Vips is not defined
  def without_libvips
    vips = Object.send(:remove_const, :Vips)
    transformer, ActiveStorage.variant_transformer = ActiveStorage.variant_transformer, nil
    yield
  ensure
    Object.const_set(:Vips, vips)
    ActiveStorage.variant_transformer = transformer
  end

  def stored_files
    root = Pathname(ActiveStorage::Blob.service.root)
    root.glob("**/*").select(&:file?)
  end
end

ActiveSupport.on_load(:active_support_test_case) { include ReceiptHelper }
