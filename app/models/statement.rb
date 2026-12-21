module Statement
  # Text that is safe to match against UTF-8 regexes. Binary or broken strings would raise other exceptions.
  def self.text?(value)
    value.is_a?(String) && (value.ascii_only? || (value.encoding == Encoding::UTF_8 && value.valid_encoding?))
  end
end
