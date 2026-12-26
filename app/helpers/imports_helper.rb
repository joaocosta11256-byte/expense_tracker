module ImportsHelper
  IMPORT_FLAGS = {
    duplicate: "Already imported",
    recurring: "Maybe posted by a recurring entry",
    recorded: "Maybe already recorded"
  }.freeze

  def import_flag_label(flag) = IMPORT_FLAGS.fetch(flag)

  # The header cells are the statement's text: they are only ever output through ERB (escaped).
  def import_column_options(import)
    import.headers.each_with_index.map { |header, index| [ (header.presence || "Column #{index + 1}").truncate(40), index ] }
  end

  def import_header_row_options(import)
    import.records.first(10).each_with_index.map { |cells, index| [ "Row #{index + 1}: #{cells.join(', ').truncate(70)}", index ] }
  end

  # A few values of the amount column(s), to help choose the number format
  def import_amount_samples(import)
    columns = [ import.amount_column, import.debit_column, import.credit_column ].compact
    import.table.rows.flat_map { |cells| cells.values_at(*columns) }.reject(&:blank?).uniq.first(5)
  end

  # The saved format, else the one the values prove, else none: the user is asked
  def import_number_format(import)
    return import.number_format if import.number_format

    Statement::AmountParser.guess_format(import.table.rows.flat_map { |cells| cells.values_at(*[ import.amount_column, import.debit_column, import.credit_column ].compact) }.reject(&:blank?).first(200))&.to_s
  end

  def import_field_class(import, attribute)
    entry_field_class(import, attribute)
  end
end
