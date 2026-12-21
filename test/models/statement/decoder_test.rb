require "test_helper"

class Statement::DecoderTest < ActiveSupport::TestCase
  test "keeps valid UTF-8" do
    text = Statement::Decoder.call("Café;1\n".b)
    assert_equal "Café;1\n", text
    assert_equal Encoding::UTF_8, text.encoding
  end

  test "strips the UTF-8 byte order mark" do
    assert_equal "Date,Amount", Statement::Decoder.call("\xEF\xBB\xBFDate,Amount".b)
  end

  test "falls back to Windows-1252 when the bytes are not UTF-8" do
    bytes = "Pão;Salário €".encode("Windows-1252").b
    text = Statement::Decoder.call(bytes)
    assert_equal "Pão;Salário €", text
    assert_equal Encoding::UTF_8, text.encoding
  end

  test "rejects NUL bytes" do
    assert_raises(Statement::Error) { Statement::Decoder.call("a;b\0c".b) }
  end

  test "rejects UTF-16 input, which is full of NUL bytes" do
    assert_raises(Statement::Error) { Statement::Decoder.call("a;b".encode("UTF-16LE").b) }
  end

  test "rejects bytes undefined in Windows-1252" do
    assert_raises(Statement::Error) { Statement::Decoder.call("a;\x81".b) }
  end

  test "does not modify the string it is given" do
    bytes = "Pão".encode("Windows-1252").b
    Statement::Decoder.call(bytes)
    assert_equal Encoding::BINARY, bytes.encoding
  end
end

class Statement::DecoderBomTest < ActiveSupport::TestCase
  test "strips a repeated byte order mark" do
    assert_equal "a;b", Statement::Decoder.call("\xEF\xBB\xBF\xEF\xBB\xBFa;b".b)
  end
end
