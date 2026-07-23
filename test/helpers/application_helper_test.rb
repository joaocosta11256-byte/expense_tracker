require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "format_currency formats with euro suffix" do
    assert_equal "1,234.56 €", format_currency(1234.56)
    assert_equal "25.50 €", format_currency(25.5)
  end
end
