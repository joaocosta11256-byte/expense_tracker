module Statement
  class DateParser
    DAY_FIRST = %r{\A(\d{1,2})([-/.])(\d{1,2})\2(\d{4})\z}
    YEAR_FIRST = /\A(\d{4})-(\d{2})-(\d{2})\z/

    def self.parse(text)
      raise Error, "Unrecognised date." unless Statement.text?(text)

      text = text.strip
      if (match = DAY_FIRST.match(text))
        build(match[4], match[3], match[1])
      elsif (match = YEAR_FIRST.match(text))
        build(match[1], match[2], match[3])
      else
        raise Error, "Unrecognised date."
      end
    end

    def self.build(year, month, day)
      year, month, day = Integer(year, 10), Integer(month, 10), Integer(day, 10)
      date = Date.new(year, month, day) if Date.valid_date?(year, month, day)
      unless date&.between?(ApplicationRecord::EARLIEST_DATE, ApplicationRecord.latest_date)
        raise Error, "Unrecognised date."
      end

      date
    end
    private_class_method :build
  end
end
