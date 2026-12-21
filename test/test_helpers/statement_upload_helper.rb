# Builds uploads the way Rack hands them to a controller, for model tests.
module StatementUploadHelper
  def uploaded(content, name: "statement.csv")
    tempfile = Tempfile.new([ "upload", ".csv" ], binmode: true)
    tempfile.write(content.b)
    tempfile.rewind
    ActionDispatch::Http::UploadedFile.new(tempfile: tempfile, filename: name, type: "text/csv")
  end

  def statement_fixture(name)
    File.binread(file_fixture("statements/#{name}"))
  end
end

ActiveSupport.on_load(:active_support_test_case) { include StatementUploadHelper }
