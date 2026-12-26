module Statement
  # Decoded statement text to a header row and data rows. Cells are trimmed strings.
  class Table
    DELIMITERS = [ ";", ",", "\t" ].freeze

    attr_reader :delimiter, :header_row, :headers, :rows, :records

    # Takes what Decoder returns. header_row is an index among the non-empty lines; by default it is the first line with the usual column count.
    def self.parse(text, header_row: nil)
      raise Error, "The statement is not text." unless Statement.text?(text) && !text.include?("\0")

      delimiter, records = detect(text)
      from_records(records, header_row: header_row, delimiter: delimiter)
    end

    # The same choice and checks over records already split into cells (every non-empty line, preamble included).
    def self.from_records(records, delimiter:, header_row: nil)
      raise Error, "The statement has no columns." if records.empty?

      header_row = choose_header_row(records, header_row)
      width = records[header_row].size
      raise Error, "The header row has no columns." if width < 2

      rows = records.drop(header_row + 1)
      raise Error, "A row has the wrong number of columns." unless rows.all? { |row| row.size == width }

      new(delimiter, header_row, records[header_row], rows, records)
    end

    # The first line that can be the header: from there on, every line has the same number of columns.
    def self.first_header_row(records)
      width = records.last.size
      (records.rindex { |cells| cells.size != width } || -1) + 1
    end

    def initialize(delimiter, header_row, headers, rows, records)
      @delimiter, @header_row, @headers, @rows, @records = delimiter, header_row, headers, rows, records
    end

    def self.detect(text)
      candidates = DELIMITERS.filter_map do |delimiter|
        records = records(text, delimiter)
        [ delimiter, records, modal_count(records) ] if records
      end
      raise Error, "The statement is not a valid CSV file." if candidates.empty?

      delimiter, records, score = candidates.max_by { |_, _, count| count }
      raise Error, "The statement has no columns." if score.zero?

      [ delimiter, records ]
    end
    private_class_method :detect

    def self.records(text, delimiter)
      CSV.parse(text, col_sep: delimiter, skip_blanks: true)
         .map { |row| row.map { |cell| cell.to_s.strip } }
         .reject { |row| row.all?(&:empty?) }
    rescue CSV::MalformedCSVError
      nil
    end
    private_class_method :records

    # How many lines have the most common width, when that width is at least two columns.
    def self.modal_count(records)
      width, count = records.map(&:size).tally.max_by { |size, tally| [ tally, size ] }
      width.to_i >= 2 ? count : 0
    end
    private_class_method :modal_count

    def self.choose_header_row(records, header_row)
      if header_row
        raise Error, "The header row does not exist." unless header_row.is_a?(Integer) && header_row.between?(0, records.size - 1)

        return header_row
      end

      width = records.map(&:size).tally.max_by { |size, tally| [ tally, size ] }.first
      records.index { |row| row.size == width }
    end
    private_class_method :choose_header_row
  end
end
