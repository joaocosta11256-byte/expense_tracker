# The colours of the categories: the suggested ones and how well any colour can be seen
module Category::Color
  FORMAT = /\A#\h{6}\z/

  # In the order they are given out, so the first ones are the easiest to tell apart
  SUGGESTED = {
    "Blue" => "#00549C", "Ochre" => "#9C780C", "Lavender" => "#8A72F4", "Plum" => "#900078",
    "Jade" => "#249C78", "Crimson" => "#B40000", "Forest" => "#006C48", "Pink" => "#D854B4",
    "Violet" => "#6C48CC", "Mauve" => "#9C5478", "Sky" => "#3090CC", "Coral" => "#E46060"
  }.freeze

  # What the picker shows until another colour is chosen
  CUSTOM_DEFAULT = "#5A5752"

  # The darkest a card gets: surface-50 at 80% over the end of the page's gradient
  BACKGROUND = "#F3F1ED"
  MIN_CONTRAST = 3

  def self.faint?(color)
    contrast(color, BACKGROUND) < MIN_CONTRAST
  end

  # WCAG 2 contrast ratio. The category-color Stimulus controller does the same sum in the browser.
  def self.contrast(one, other)
    lighter, darker = [ luminance(one), luminance(other) ].sort.reverse
    (lighter + 0.05) / (darker + 0.05)
  end

  def self.luminance(color)
    red, green, blue = color.scan(/\h{2}/).map do |channel|
      value = channel.hex / 255.0
      value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055)**2.4
    end
    0.2126 * red + 0.7152 * green + 0.0722 * blue
  end
  private_class_method :luminance
end
