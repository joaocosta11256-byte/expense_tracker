module Statement
  class Decoder
    BOM = "\xEF\xBB\xBF".b.freeze

    # Bytes of an uploaded file to UTF-8 text. Banks export either UTF-8 or Windows-1252.
    def self.call(bytes)
      raise Error, "The statement is not text." unless bytes.is_a?(String)

      data = bytes.b
      raise Error, "The statement contains NUL bytes." if data.include?("\0")

      data = data.delete_prefix(BOM) while data.start_with?(BOM)
      utf8 = data.dup.force_encoding(Encoding::UTF_8)
      return utf8 if utf8.valid_encoding?

      data.force_encoding(Encoding::Windows_1252).encode(Encoding::UTF_8)
    rescue Encoding::UndefinedConversionError
      raise Error, "The statement's encoding is not recognised.", cause: nil
    end
  end
end
