require "test_helper"

class Statement::TableTest < ActiveSupport::TestCase
  test "detects each delimiter" do
    { ";" => "a;b;c\n1;2;3\n", "," => "a,b,c\n1,2,3\n", "\t" => "a\tb\tc\n1\t2\t3\n" }.each do |delimiter, text|
      table = Statement::Table.parse(text)
      assert_equal delimiter, table.delimiter
      assert_equal %w[a b c], table.headers
      assert_equal [ %w[1 2 3] ], table.rows
    end
  end

  test "a delimiter inside quotes does not count" do
    table = Statement::Table.parse("date,description,amount\n2026-03-02,\"Coffee; Lisbon\",-3.50\n")
    assert_equal ",", table.delimiter
    assert_equal "Coffee; Lisbon", table.rows.first[1]
  end

  test "skips the preamble before the header row" do
    table = Statement::Table.parse("Statement\nOwner;Test\nDate;Text;Amount\n01/03/2026;Shop;5,00\n02/03/2026;Bar;6,00\n")
    assert_equal %w[Date Text Amount], table.headers
    assert_equal 2, table.rows.size
    assert_equal 2, table.header_row
  end

  test "the first possible header row is where every line starts having the same number of columns" do
    assert_equal 0, Statement::Table.first_header_row([ %w[a b], %w[1 2] ])
    assert_equal 3, Statement::Table.first_header_row([ %w[x], %w[a b], %w[x], %w[a b], %w[1 2] ])

    records = [ %w[Info], %w[Date Text Amount], %w[1 2 3], %w[4 5 6] ]
    accepted = records.each_index.select { |row| Statement::Table.from_records(records, delimiter: ",", header_row: row) rescue false }
    assert_equal accepted.first, Statement::Table.first_header_row(records)
  end

  test "the header row can be chosen by hand" do
    text = "Period;01/03/2026;31/03/2026\nDate;Text;Amount\n01/03/2026;Shop;5,00\n"
    assert_equal %w[Period 01/03/2026 31/03/2026], Statement::Table.parse(text).headers
    table = Statement::Table.parse(text, header_row: 1)
    assert_equal %w[Date Text Amount], table.headers
    assert_equal 1, table.rows.size
  end

  test "ignores blank lines, trims cells and reads CRLF" do
    table = Statement::Table.parse("a ; b\r\n\r\n 1 ; 2 \r\n")
    assert_equal %w[a b], table.headers
    assert_equal [ %w[1 2] ], table.rows
  end

  test "empty cells are empty strings" do
    assert_equal [ [ "1", "", "3" ] ], Statement::Table.parse("a;b;c\n1;;3\n").rows
  end

  test "a row with the wrong number of columns is an error" do
    assert_raises(Statement::Error) { Statement::Table.parse("a;b;c\n1;2;3\n4;5\n") }
  end

  test "text without columns is an error" do
    assert_raises(Statement::Error) { Statement::Table.parse("") }
    assert_raises(Statement::Error) { Statement::Table.parse("just one column\nanother\n") }
  end

  test "malformed quoting is an error" do
    assert_raises(Statement::Error) { Statement::Table.parse("a;b\n\"1;2\n") }
  end

  test "an unknown header row is an error" do
    assert_raises(Statement::Error) { Statement::Table.parse("a;b\n1;2\n", header_row: 5) }
    assert_raises(Statement::Error) { Statement::Table.parse("a;b\n1;2\n", header_row: -1) }
  end

  test "errors never carry the statement's content" do
    secret = "SECRET-DESCRIPTION"
    [ "a;b;c\n#{secret};2\n", "a;b\n\"#{secret};2\n" ].each do |text|
      error = assert_raises(Statement::Error) { Statement::Table.parse(text) }
      assert_no_match secret, error.message
      assert_nil error.cause
    end
  end
end

class Statement::TableInputTest < ActiveSupport::TestCase
  test "only text that went through the decoder is accepted" do
    [ nil, 5, "a;b\n\xFF;2".b, "a;b\n\xFF;2", "a;b\n1;2\0\n" ].each do |input|
      assert_raises(Statement::Error, input.inspect) { Statement::Table.parse(input) }
    end
  end
end

class Statement::TableRecordsTest < ActiveSupport::TestCase
  RECORDS = [ %w[Period 01/03 31/03], %w[Date Text Amount], %w[01/03 Shop 5,00], %w[02/03 Bar 6,00] ].freeze

  test "parse keeps every record, preamble included" do
    table = Statement::Table.parse("Period;01/03;31/03\nDate;Text;Amount\n01/03;Shop;5,00\n02/03;Bar;6,00\n")
    assert_equal RECORDS, table.records
  end

  test "from_records picks the header row again without the text" do
    table = Statement::Table.from_records(RECORDS, header_row: 1, delimiter: ";")
    assert_equal %w[Date Text Amount], table.headers
    assert_equal 2, table.rows.size
    assert_equal ";", table.delimiter
    assert_equal RECORDS, table.records
  end

  test "from_records applies the same checks as parse" do
    assert_raises(Statement::Error) { Statement::Table.from_records([ %w[a b c], %w[1 2] ], header_row: 0, delimiter: ";") }
    assert_raises(Statement::Error) { Statement::Table.from_records([], delimiter: ";") }
    assert_raises(Statement::Error) { Statement::Table.from_records(RECORDS, header_row: 9, delimiter: ";") }
    assert_raises(Statement::Error) { Statement::Table.from_records([ %w[only] ], header_row: 0, delimiter: ";") }
  end
end
