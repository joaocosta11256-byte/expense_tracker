require "test_helper"

class Statement::SampleFileTest < ActiveSupport::TestCase
  test "the sample statement in docs is read in full, with its columns guessed" do
    import = Import.from_upload(users(:one), uploaded(Rails.root.join("docs/sample-statement.csv").binread))
    assert import.update_mapping(number_format: "us", date_column: import.date_column, description_column: import.description_column, amount_column: import.amount_column)

    # Without rules: the test is about reading the file, not about what a user's rules make of it
    rows = Import::Preview.new(Import.find(import.id), rules: [], categories: []).rows
    assert_operator rows.size, :>=, 8
    assert_empty rows.filter_map(&:error)
    assert_equal %w[expense income], rows.map(&:kind).uniq.sort
  end
end
