require "test_helper"

class ImportRowTest < ActiveSupport::TestCase
  FILE = { "date" => "2026-03-02", "amount" => "-3.5", "description" => "Bakery" }.freeze

  setup do
    import = Import.from_upload(users(:one), uploaded("Date,Description,Amount\n2026-03-02,Bakery,-3.50\n"))
    @row = import.rows.second
  end

  test "only what differs from the file is kept, in one canonical form" do
    assert @row.correct({ date: "2026-03-02", amount: " -4,20 ", description: " Bakery on the corner " }, file: FILE)
    assert_equal({ "amount" => "-4.2", "description" => "Bakery on the corner" }, @row.reload.correction)
  end
  test "a value that an entry could not hold is refused and nothing is stored" do
    [
      { date: "31/02/2026" }, { date: "1969-12-31" }, { date: "x" },
      { amount: "0" }, { amount: "abc" }, { amount: "1e400" }, { amount: "1.234" }, { amount: "1,000" }, { amount: "100000000" }, { amount: "-100000000" },
      { description: "a" * 256 }
    ].each do |change|
      row = ImportRow.find(@row.id)
      assert_not row.correct(change, file: FILE), "accepted #{change}"
      assert_equal change.keys, row.errors.attribute_names, change.inspect
      assert_nil ImportRow.find(@row.id).correction
    end
  end

  test "blank fields and the file's own values remove the correction" do
    assert @row.correct({ description: "Other" }, file: FILE)
    assert ImportRow.find(@row.id).correct({ date: "", amount: "-3,50", description: "Bakery" }, file: FILE)
    assert_nil ImportRow.find(@row.id).correction
  end
end
