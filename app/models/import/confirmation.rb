# Turns an import's ready rows into entries, all or nothing. Rows left out go away with the statement.
class Import::Confirmation
  Result = Data.define(:status, :count)

  def initialize(import)
    @import = import
  end

  # `seen_digest` is the digest of the preview the user was looking at. Everything is checked again under
  # the lock, which reloads the import: a second confirmation finds confirmed_at and writes nothing.
  def call(seen_digest)
    @import.with_lock do
      next Result.new(:already, @import.entries_count) if @import.confirmed_at
      raise ActiveRecord::RecordNotFound unless @import.live?
      next Result.new(:unmapped, 0) unless @import.mapped?

      preview = @import.preview
      next Result.new(:nothing, 0) if preview.ready.empty?
      next Result.new(:changed, 0) unless ActiveSupport::SecurityUtils.secure_compare(preview.digest, seen_digest.to_s)

      write(preview.ready)
    end
  end

  private
    def write(rows)
      rows.each do |row|
        Entry.create!(category: row.category, date: row.date, amount: row.amount.abs, description: row.description, import_key: row.import_key, import_occurrence: row.import_occurrence)
      end
      @import.update!(confirmed_at: Time.current, entries_count: rows.size)
      @import.purge!
      Result.new(:added, rows.size)
    end
end
