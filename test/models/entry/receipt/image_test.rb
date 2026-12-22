require "test_helper"

class Entry::Receipt::ImageTest < ActiveSupport::TestCase
  setup { @entry = entries(:groceries) }

  test "a photo loses its location, phone model and every other metadata" do
    original = file_fixture("receipts/photo_with_location.jpg").binread
    [ "Exif", "Invented Phone", "Invented XMP", "Invented comment" ].each { |text| assert_includes original, text.b }

    stored = attach_receipt(@entry, "photo_with_location.jpg").download

    [ "Exif", "Invented" ].each { |text| assert_not_includes stored, text.b }
    assert_empty Vips::Image.new_from_buffer(stored, "").get_fields.grep(/exif|xmp|iptc|icc|comment/i)
  end

  test "a photo taken sideways is stored upright" do
    image = Vips::Image.new_from_buffer(attach_receipt(@entry, "photo_with_location.jpg").download, "")

    assert_equal [ 240, 320 ], [ image.width, image.height ]
    # The red band along the top of the sensor's image ends up on the right
    assert_operator image.getpoint(230, 160)[1], :<, 80
    assert_operator image.getpoint(10, 160)[1], :>, 200
  end

  test "a large photo is reduced and a small one keeps its size" do
    large = Vips::Image.black(4000, 1000, bands: 3).copy(interpretation: :srgb).jpegsave_buffer
    Entry::Receipt.attach(@entry, receipt_bytes(large))
    image = Vips::Image.new_from_buffer(@entry.reload.receipt.download, "")
    assert_equal [ 3000, 750 ], [ image.width, image.height ]

    image = Vips::Image.new_from_buffer(attach_receipt(@entry).download, "")
    assert_equal [ 240, 320 ], [ image.width, image.height ]
  end

  test "an image with too many pixels is rejected from its header alone" do
    error = assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, receipt_bytes(png_claiming(10_000, 5_001))) }
    assert_equal "The image is larger than 50 megapixels.", error.message

    # Within the limit, the same file only fails once it is decoded
    error = assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, receipt_bytes(png_claiming(10_000, 5_000))) }
    assert_equal "The image could not be read. It may be damaged.", error.message
    assert_empty stored_files
  end

  test "a truncated image is rejected" do
    %w[receipt.jpg receipt.png receipt.webp].each do |name|
      content = file_fixture("receipts/#{name}").binread
      error = assert_raises(Entry::Receipt::Error, name) { Entry::Receipt.attach(@entry, receipt_bytes(content.first(content.bytesize / 2))) }
      assert_equal "The image could not be read. It may be damaged.", error.message
    end
  end

  test "data hidden after the image is not kept" do
    content = file_fixture("receipts/receipt.png").binread + "<script>alert(1)</script>"
    Entry::Receipt.attach(@entry, receipt_bytes(content))

    assert_not_includes @entry.reload.receipt.download, "<script>"
  end

  test "a JPEG with an absurd number of scans is rejected" do
    content = file_fixture("receipts/receipt.jpg").binread
    scans = content.scan("\xFF\xDA".b).size

    Entry::Receipt.attach(@entry, receipt_bytes(content + "\xFF\xDA".b * (100 - scans)))
    error = assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, receipt_bytes(content + "\xFF\xDA".b * (101 - scans))) }
    assert_equal "The image is too complex to process. Save it as a regular JPEG and try again.", error.message
  end

  test "without libvips images are refused and PDFs still work" do
    without_libvips do
      error = assert_raises(Entry::Receipt::Error) { Entry::Receipt.attach(@entry, receipt_upload) }
      assert_equal "Images can't be processed on this server: libvips is not installed. PDF files still work.", error.message
      assert_equal "application/pdf", attach_receipt(@entry, "receipt.pdf").content_type
    end
  end
end
