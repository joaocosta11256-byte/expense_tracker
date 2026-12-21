require "test_helper"

class Statement::ColumnGuessTest < ActiveSupport::TestCase
  test "guesses English headers" do
    assert_equal({ date: 0, description: 1, amount: 2 }, Statement::ColumnGuess.call(%w[Date Description Amount]))
  end

  test "guesses Portuguese headers, ignoring case and accents" do
    guess = Statement::ColumnGuess.call([ "DATA", "Descrição", "Débito", "Crédito", "Saldo" ])
    assert_equal({ date: 0, description: 1, debit: 2, credit: 3 }, guess)
  end

  test "bank style names" do
    assert_equal({ date: 0, description: 1, amount: 2 }, Statement::ColumnGuess.call([ "Posted", "Details", "Amount" ]))
    assert_equal({ date: 0, description: 1, amount: 2 }, Statement::ColumnGuess.call([ "Data", "Movimento", "Montante" ]))
  end

  test "a column is used once and unknown headers are left out" do
    assert_equal({ date: 1 }, Statement::ColumnGuess.call([ "Foo", "Date", "Date" ]))
    assert_equal({}, Statement::ColumnGuess.call([ "", "x" ]))
  end

  test "an amount column wins over debit and credit columns" do
    guess = Statement::ColumnGuess.call(%w[Date Description Amount Debit Credit])
    assert_equal({ date: 0, description: 1, amount: 2 }, guess)
  end
end
