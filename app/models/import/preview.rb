# What each row of an import would become, worked out from the stored cells, the mapping, the user's choices
# and rules each time it is shown. Nothing is stored here and nothing is written to entries.
class Import::Preview
  NEAR_DAYS = 3

  # The entry a row looks like
  Match = Data.define(:date, :description)

  Row = Data.define(:record, :number, :date, :description, :amount, :kind, :category, :status, :error, :import_key, :import_occurrence, :flag, :match) do
    def initialize(import_key: nil, import_occurrence: nil, flag: nil, match: nil, **rest) = super(import_key:, import_occurrence:, flag:, match:, **rest)
  end

  # `rules` are the user's, ordered and loaded by the caller (see CategorizationRule.category_for).
  # `categories` are the user's too: a chosen category id only resolves among them.
  def initialize(import, rules:, categories:)
    @import, @rules, @categories = import, rules, categories.index_by(&:id)
  end

  def rows(limit: nil)
    all = (@all ||= number_entries(flag_lookalikes(flag_duplicates(data_rows.each_with_index.map { |record, index| build(record, index + 1) }))))
    limit ? all.first(limit) : all
  end

  def ready = rows.select { |row| row.status == :ready }

  # Changes with anything that confirming would write, so a confirmation of an outdated screen is noticed
  def digest
    written = ready.map { |row| [ row.record.id, row.date.iso8601, row.amount.to_s("F"), row.description, row.category.id, row.import_key, row.import_occurrence ] }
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

  def problems = rows.select { |row| row.status.in?(%i[needs_category error duplicate recurring recorded]) }

  def counts = { ready: 0, needs_category: 0, error: 0, skipped: 0, duplicate: 0, recurring: 0, recorded: 0 }.merge(rows.map(&:status).tally)

  private
    # The key is what the file says, so correcting a row doesn't hide it from the next upload. A row the file
    # doesn't give a date and amount for falls back to the corrected values. With n entries already under a
    # key, the first n rows with it are duplicates, skipped or not.
    def flag_duplicates(built)
      keyed = built.map do |row|
        base = identity(row)
        base ? row.with(import_key: import_key(base)) : row
      end

      pairs = @import.user.entries.where(import_key: keyed.filter_map(&:import_key).uniq).pluck(:import_key, :import_occurrence)
      @taken = pairs.group_by(&:first).transform_values { |found| found.map(&:last).to_set }
      unmatched = @taken.transform_values(&:size)

      keyed.map do |row|
        next row unless unmatched.fetch(row.import_key, 0).positive?

        unmatched[row.import_key] -= 1
        flagged(row, :duplicate)
      end
    end

    # Each entry to be written gets the lowest free number under its key
    def number_entries(built)
      used = @taken.transform_values(&:dup)

      built.map do |row|
        next row unless row.status == :ready && row.import_key

        numbers = (used[row.import_key] ||= Set.new)
        number = 1
        number += 1 while numbers.include?(number)
        numbers << number
        row.with(import_occurrence: number)
      end
    end

    # Soft warnings: the same amount and kind, a few days from something a recurring entry posted or that was
    # typed in by hand. A row already accounted for leaves the entry typed in by hand to another row.
    def flag_lookalikes(built)
      entries = @import.user.entries
      posted = closest_rows(built, entries.where.not(recurring_entry_id: nil))
      others = built.reject { |row| row.flag || posted.key?(row.number) }
      recorded = closest_rows(others, entries.where(recurring_entry_id: nil, import_key: nil), reaches: 0..NEAR_DAYS)

      built.map do |row|
        next row if row.flag
        next flagged(row, :recurring) if posted.key?(row.number)

        match = recorded[row.number]
        match ? flagged(row.with(match: match), :recorded) : row
      end
    end

    # Row numbers with the entry each one looks like. An entry accounts for one row at most, the closest in
    # date. Skipped rows still take theirs, so the warning doesn't move to a neighbour. With growing `reaches`
    # the closest pairs are made first; with one, the entries choose in date order.
    def closest_rows(built, entries, reaches: [ NEAR_DAYS ])
      dated = built.select { |row| row.date && row.amount }
      return {} if dated.empty?

      first, last = dated.map(&:date).minmax
      free = dated.group_by { |row| [ row.date, row.amount.abs, row.kind ] }
      found = entries.where(date: (first - NEAR_DAYS)..(last + NEAR_DAYS)).order(:date, :id)
                     .pluck(:date, :amount, "categories.kind", :description)

      reaches.each_with_object({}) do |reach, taken|
        found.reject! do |date, amount, kind, description|
          row = ((date - reach)..(date + reach)).filter_map { |day| free[[ day, amount, kind ]]&.first }
                                                .min_by { |near| [ (near.date - date).abs, near.number ] }
          next unless row

          free[[ row.date, amount, kind ]].shift
          taken[row.number] = Match.new(date, description)
        end
      end
    end

    # A flagged row stays out until the user includes it. Errors and skipped rows are out anyway.
    def flagged(row, flag)
      left_out = row.record.included_flag != flag.to_s && row.status.in?(%i[ready needs_category])
      row.with(flag: flag, status: left_out ? flag : row.status)
    end

    def identity(row)
      file = file_values(row.record)
      date = file["date"] || row.date&.iso8601
      amount = file["amount"] || row.amount&.to_s("F")
      [ date, amount, CategorizationRule.normalize(file["description"].presence || row.description) ] if date && amount
    end

    # HMAC with the user in it: the unique index is then per user, and the value says nothing about the row
    def import_key(base)
      secret = Rails.application.key_generator.generate_key("import_key", 32)
      OpenSSL::HMAC.hexdigest("SHA256", secret, [ @import.user_id, *base ].to_json)
    end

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
