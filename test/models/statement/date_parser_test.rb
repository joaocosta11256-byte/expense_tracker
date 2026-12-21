require "test_helper"

class Statement::DateParserTest < ActiveSupport::TestCase
  test "reads day first with -, / and ." do
    expected = Date.new(2026, 4, 3)
    [ "03-04-2026", "03/04/2026", "03.04.2026", "3/4/2026", " 03/04/2026 " ].each do |text|
      assert_equal expected, Statement::DateParser.parse(text), text
    end
  end

  test "reads year first with -" do
    assert_equal Date.new(2026, 4, 3), Statement::DateParser.parse("2026-04-03")
  end

  test "rejects dates that do not exist" do
    [ "31/02/2026", "2026-13-01", "00/01/2026", "2026-02-30" ].each do |text|
      assert_raises(Statement::Error, text) { Statement::DateParser.parse(text) }
    end
  end

  test "rejects absurd years" do
    year = Date.current.year
    [ "01/01/0026", "0026-01-01", "01/01/1969", "01/01/#{year + 2}", "9999-12-31" ].each do |text|
      assert_raises(Statement::Error, text) { Statement::DateParser.parse(text) }
    end
  end

  test "accepts the earliest and latest sensible years" do
    assert_equal Date.new(1970, 1, 1), Statement::DateParser.parse("01/01/1970")
    assert_equal Date.new(Date.current.year + 1, 1, 1), Statement::DateParser.parse("01/01/#{Date.current.year + 1}")
  end

  test "rejects two-digit years, mixed separators, other formats and blanks" do
    [ "03/04/26", "03/04.2026", "2026/04/03", "April 3, 2026", "20260403", "", "  ", nil, 20_260_403 ].each do |value|
      assert_raises(Statement::Error, value.inspect) { Statement::DateParser.parse(value) }
    end
  end

  test "errors never carry the cell's content" do
    error = assert_raises(Statement::Error) { Statement::DateParser.parse("SECRET-DATE") }
    assert_no_match "SECRET", error.message
  end
end

class Statement::DateParserEncodingTest < ActiveSupport::TestCase
  test "text that is not valid UTF-8 is a Statement::Error" do
    [ "1/2/2026\xFF", "\xFF", "01/01/2026\xFF".b ].each do |text|
      assert_raises(Statement::Error) { Statement::DateParser.parse(text) }
    end
  end
end
