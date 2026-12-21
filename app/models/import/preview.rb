# What each row of an import would become, worked out from the stored cells, the mapping and the user's
# rules each time it is shown. Nothing is stored and nothing is written to entries.
class Import::Preview
  Row = Data.define(:number, :date, :description, :amount, :kind, :category, :status, :error)

  # `rules` are the user's, ordered and loaded by the caller (see CategorizationRule.category_for)
  def initialize(import, rules:)
    @import, @rules = import, rules
  end

  def rows(limit: nil)
    all = (@all ||= @import.table.rows.each_with_index.map { |cells, index| build(cells, index + 1) })
    limit ? all.first(limit) : all
  end

  def problems = rows.reject { |row| row.status == :ready }

  def counts = { ready: 0, needs_category: 0, error: 0 }.merge(rows.map(&:status).tally)

  private
    def build(cells, number)
      description = cells[@import.description_column].to_s
      date = Statement::DateParser.parse(cells[@import.date_column])
      raise Statement::Error, "The description is empty." if description.blank?

      amount = parse_amount(cells)
      raise Statement::Error, "The amount is zero." if amount.zero?
      raise Statement::Error, "The amount is too large." if amount.abs >= ApplicationRecord::AMOUNT_LIMIT

      kind = amount.negative? ? "expense" : "income"
      category = CategorizationRule.category_for(description, @rules)
      return Row.new(number, date, description, amount, kind, nil, :needs_category, nil) unless category
      raise Statement::Error, "The rule's category is not #{kind == 'expense' ? 'an expense' : 'an income'} category." if category.kind != kind

      Row.new(number, date, description, amount, kind, category, :ready, nil)
    rescue Statement::Error => error
      Row.new(number, date, description, amount, kind, category, :error, error.message)
    end

    def parse_amount(cells)
      format = @import.number_format.to_sym
      if @import.amount_column
        Statement::AmountParser.signed(format: format, amount: cells[@import.amount_column])
      else
        Statement::AmountParser.signed(format: format, debit: cells[@import.debit_column], credit: cells[@import.credit_column])
      end
    end
end
