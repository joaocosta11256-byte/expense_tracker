require "test_helper"

# End to end over the invented statements: bytes in, dates and signed amounts out.
class Statement::FixturesTest < ActiveSupport::TestCase
  def read(name) = Statement::Table.parse(Statement::Decoder.call(file_fixture("statements/#{name}").binread))

  def column(table, name) = table.headers.index(name)

  test "Latin-1, semicolons, preamble, debit and credit columns" do
    table = read("latin1_semicolon_debit_credit.csv")
    assert_equal ";", table.delimiter
    assert_equal %w[Data Descrição Débito Crédito Saldo], table.headers
    assert_equal 3, table.rows.size

    format = Statement::AmountParser.guess_format(table.rows.map { |row| row[column(table, "Saldo")] })
    assert_equal :eu, format

    parsed = table.rows.map do |row|
      [ Statement::DateParser.parse(row[0]), row[1],
        Statement::AmountParser.signed(format: format, debit: row[2], credit: row[3]) ]
    end
    assert_equal [ Date.new(2026, 3, 2), "Supermercado Pão Doce", BigDecimal("-45.3") ], parsed[0]
    assert_equal [ Date.new(2026, 3, 5), "Salário março", BigDecimal("1250") ], parsed[1]
    assert_equal [ Date.new(2026, 3, 8), "Renda", BigDecimal("-650") ], parsed[2]
  end

  test "UTF-8 with BOM, commas, signed amount column" do
    table = read("utf8_bom_signed.csv")
    assert_equal ",", table.delimiter
    assert_equal %w[Date Description Amount], table.headers

    amounts = table.rows.map { |row| row[2] }
    format = Statement::AmountParser.guess_format(amounts)
    assert_equal :us, format
    assert_equal [ BigDecimal("-3.5"), BigDecimal("1250"), BigDecimal("-12.5") ],
                 amounts.map { |amount| Statement::AmountParser.signed(format: format, amount: amount) }
    assert_equal "Coffee, Lisbon", table.rows[0][1]
    assert_equal "=1+1 promo", table.rows[2][1]
    assert_equal Date.new(2026, 3, 9), Statement::DateParser.parse(table.rows[2][0])
  end

  test "tabs, dd.mm.yyyy dates and US numbers" do
    table = read("tab_us_numbers.csv")
    assert_equal "\t", table.delimiter
    amounts = table.rows.map { |row| row[2] }
    format = Statement::AmountParser.guess_format(amounts)
    assert_equal :us, format
    assert_equal [ BigDecimal("-45.3"), BigDecimal("1250"), BigDecimal("12") ],
                 amounts.map { |amount| Statement::AmountParser.signed(format: format, amount: amount) }
    assert_equal Date.new(2026, 3, 2), Statement::DateParser.parse(table.rows[0][0])
  end
end
