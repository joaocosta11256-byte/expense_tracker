# Turns an uploaded file into an entry's receipt. Every check raises Error with a fixed message, so nothing
# from the file (its name included) reaches a log or a page.
class Entry::Receipt
  class Error < StandardError; end

  MAX_BYTES = 10.megabytes
  EXTENSIONS = { "image/jpeg" => "jpg", "image/png" => "png", "image/webp" => "webp", "application/pdf" => "pdf" }.freeze
  ACCEPT = EXTENSIONS.keys.join(",").freeze

  class << self
    def attach(entry, file)
      # `receipt.attach` also takes signed blob ids, so only a real upload may get that far
      raise Error, "Choose a JPEG, PNG, WebP or PDF file." unless file.is_a?(ActionDispatch::Http::UploadedFile)
      raise Error, "The file is larger than 10 MB." if file.size > MAX_BYTES

      type = content_type(file.tempfile)
      content = Image::LOADERS.key?(type) ? Image.clean(file.tempfile.path, type) : file.tempfile
      store(content, type) do |blob|
        # Two uploads at once can't leave an entry with two receipts
        entry.with_lock do
          entry.receipt.attach(blob) || raise(Error, "The receipt could not be saved. Check that the entry itself is valid.")
        end
      end
    end

    private
      # Attaching an upload directly writes the file after the commit, so a full disk would lose the current
      # receipt. Here the file is written first, and removed if anything after that fails.
      def store(io, type)
        key = ActiveStorage::Blob.generate_unique_secure_token
        yield ActiveStorage::Blob.create_and_upload!(key: key, io: io, filename: "receipt.#{EXTENSIONS.fetch(type)}", content_type: type, identify: false)
      rescue StandardError
        ActiveStorage::Blob.find_by(key: key)&.purge
        raise
      end

      # Marcel falls back to the name and the browser's header when given them, so it only gets the bytes
      def content_type(io)
        type = Marcel::MimeType.for(io)
        raise Error, "Choose a JPEG, PNG, WebP or PDF file." unless EXTENSIONS.key?(type)

        type
      end
  end
end
