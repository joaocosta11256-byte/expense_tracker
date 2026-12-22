require "test_helper"

class Category::ColorTest < ActiveSupport::TestCase
  test "the suggested colours are different, valid and easy to see" do
    colors = Category::Color::SUGGESTED.values
    assert_equal 12, colors.uniq.size
    colors.each do |color|
      assert_match Category::Color::FORMAT, color
      assert_not Category::Color.faint?(color), color
    end
  end

  test "contrast follows WCAG" do
    assert_in_delta 21, Category::Color.contrast("#000000", "#FFFFFF"), 0.001
    assert_in_delta 1, Category::Color.contrast("#A4771C", "#A4771C"), 0.001
    assert_in_delta 4.54, Category::Color.contrast("#FFFFFF", "#767676"), 0.01
  end

  test "a colour close to the background is faint" do
    [ "#FFFFFF", "#E8D9A0", "#F3F1ED" ].each { |color| assert Category::Color.faint?(color), color }
    assert_not Category::Color.faint?("#000000")
  end
end
