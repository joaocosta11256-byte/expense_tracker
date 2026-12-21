# What each row of an import would become, worked out from the stored cells, the mapping, the user's choices
# and rules each time it is shown. Nothing is stored here and nothing is written to entries.
class Import::Preview
  Row = Data.define(:record, :number, :date, :description, :amount, :kind, :category, :status, :error)

  # `rules` are the user's, ordered and loaded by the caller (see CategorizationRule.category_for).
  # `categories` are the user's too: a chosen category id only resolves among them.
  def initialize(import, rules:, categories:)
    @import, @rules, @categories = import, rules, categories.index_by(&:id)
  end

  def rows(limit: nil)
    all = (@all ||= data_rows.each_with_index.map { |record, index| build(record, index + 1) })
    limit ? all.first(limit) : all
  end

  def ready = rows.select { |row| row.status == :ready }

  # Changes with anything that confirming would write, so a confirmation of an outdated screen is noticed
  def digest
    written = ready.map { |row| [ row.record.id, row.date.iso8601, row.amount.to_s("F"), row.description, row.category.id ] }
    Digest::SHA256.hexdigest(written.to_json)
  end

  def row_for(record) = build(record, record.position - @import.header_row)

  # What the file itself says for a row, in the form corrections are stored in; nil where unreadable
  def file_values(record)
    cells = record.cells
    { "date" => readable { Statement::DateParser.parse(cells[@import.date_column]).iso8601 },
      "amount" => readable { parse_amount(cells).to_s("F") },
      "description" => file_description(cells) }
  end

  def problems = rows.select { |row| row.status.in?(%i[needs_category error]) }

  def counts = { ready: 0, needs_category: 0, error: 0, skipped: 0 }.merge(rows.map(&:status).tally)

  private
    # A quoted cell can hold line breaks, which a text field would silently drop
    def file_description(cells) = cells[@import.description_column].to_s.gsub(/[\r\n]+/, " ")

    def readable
      yield
    rescue Statement::Error
      nil
    end

    # Building the table first checks that the header row and the widths still hold
    def data_rows
      @import.table
      @import.rows.drop(@import.header_row + 1)
    end

    def build(record, number)
      row = read(record, number)
      record.skipped? ? row.with(status: :skipped, error: nil) : row
    end

    def read(record, number)
      cells = record.cells
      fix = record.correction || {}
      description = fix["description"] || file_description(cells)
      date = Statement::DateParser.parse(fix["date"] || cells[@import.date_column])
      raise Statement::Error, "The description is empty." if description.blank?
      if description.length > ImportRow::MAX_DESCRIPTION
        raise Statement::Error, "The description is longer than #{ImportRow::MAX_DESCRIPTION} characters."
      end

      amount = fix["amount"] ? BigDecimal(fix["amount"]) : parse_amount(cells)
      raise Statement::Error, "The amount is zero." if amount.zero?
      raise Statement::Error, "The amount is too large." if amount.abs >= ApplicationRecord::AMOUNT_LIMIT

      kind = amount.negative? ? "expense" : "income"
      chosen = @categories[record.category_id]
      category = chosen || CategorizationRule.category_for(description, @rules)
      return Row.new(record, number, date, description, amount, kind, nil, :needs_category, nil) unless category
      if category.kind != kind
        raise Statement::Error, "The #{chosen ? 'chosen' : "rule's"} category is not #{kind == 'expense' ? 'an expense' : 'an income'} category."
      end

      Row.new(record, number, date, description, amount, kind, category, :ready, nil)
    rescue Statement::Error => error
      Row.new(record, number, date, description, amount, kind, category, :error, error.message)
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
