# Re-encodes an uploaded image, so what is stored has only its pixels: no location, phone model or hidden data.
class Entry::Receipt::Image
  MAX_PIXELS = 50_000_000
  MAX_SIDE = 3000
  # A progressive JPEG has about ten scans; thousands of them take half a minute to decode
  MAX_SCANS = 100
  LOADERS = { "image/jpeg" => :jpegload, "image/png" => :pngload, "image/webp" => :webpload }.freeze
  SAVERS = { "image/jpeg" => [ ".jpg", { Q: 85 } ], "image/png" => [ ".png", {} ], "image/webp" => [ ".webp", { Q: 85 } ] }.freeze

  # A hostile file within the limits can take most of a gigabyte to decode, so requests take turns
  LOCK = Mutex.new

  class << self
    # Active Storage loads ruby-vips when the app boots, and carries on without it if libvips is missing
    def available? = ActiveStorage.variant_transformer.present?

    def clean(path, type)
      raise Entry::Receipt::Error, "Images can't be processed on this server: libvips is not installed. PDF files still work." unless available?

      LOCK.synchronize { StringIO.new(encode(path, type)) }
    end

    private
      def encode(path, type)
        check_scans(path) if type == "image/jpeg"
        # Opening only reads the header, so the size is checked before anything is decoded
        header = Vips::Image.public_send(LOADERS.fetch(type), path)
        raise Entry::Receipt::Error, "The image is larger than 50 megapixels." if header.width * header.height > MAX_PIXELS

        # Also turns the image upright, which has to happen before the orientation is dropped
        image = Vips::Image.thumbnail(path, MAX_SIDE, height: MAX_SIDE, size: :down, export_profile: "srgb", fail_on: :error)
        extension, options = SAVERS.fetch(type)
        image.write_to_buffer(extension, **options, **without_metadata)
      rescue Vips::Error
        raise Entry::Receipt::Error, "The image could not be read. It may be damaged."
      end

      # Compressed data never contains this marker, so counting it is counting scans
      def check_scans(path)
        scans = File.binread(path).scan("\xFF\xDA".b).size
        raise Entry::Receipt::Error, "The image is too complex to process. Save it as a regular JPEG and try again." if scans > MAX_SCANS
      end

      def without_metadata = Vips.at_least_libvips?(8, 15) ? { keep: :none } : { strip: true }
  end
end
