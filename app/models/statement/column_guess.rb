module Statement
  # A first guess of which column is which, from header words in English and Portuguese. An invented
  # convention, not any bank's: the user always confirms it.
  class ColumnGuess
    KEYWORDS = {
      date: %w[date data posted],
      description: %w[description descri details memo narrative payee movimento text],
      amount: %w[amount montante valor value],
      debit: %w[debit debito withdrawal],
      credit: %w[credit credito deposit]
    }.freeze

    # { date: 0, description: 1, ... } with only the fields that were found; a column is used once.
    def self.call(headers)
      names = headers.map { |header| CategorizationRule.normalize(header) }
      taken = []
      guess = KEYWORDS.each_with_object({}) do |(field, words), found|
        index = names.each_index.find { |i| !taken.include?(i) && words.any? { |word| names[i].include?(word) } }
        next unless index

        taken << index
        found[field] = index
      end
      guess.key?(:amount) ? guess.except(:debit, :credit) : guess
    end
  end
end
