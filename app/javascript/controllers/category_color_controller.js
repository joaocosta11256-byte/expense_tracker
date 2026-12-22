import { Controller } from "@hotwired/stimulus"

// Warns about the chosen colour before saving. The server checks it again.
export default class extends Controller {
  static targets = [ "option", "custom", "chip", "picker", "used", "usedBy", "faint" ]
  static values = { inUse: Object, background: String, minContrast: Number }

  // The browser may have restored an earlier choice
  connect() {
    this.update()
    this.paintCustomChip()
  }

  pick() {
    this.customTarget.checked = true
    this.update()
    this.paintCustomChip()
  }

  update() {
    const color = this.color
    const names = this.inUseValue[color]

    this.usedByTarget.textContent = names || ""
    this.usedTarget.hidden = !names
    this.faintTarget.hidden = !this.isFaint(color)
  }

  // The last chip. Its tick turns dark on a light colour.
  paintCustomChip() {
    const chip = this.chipTargets.at(-1)
    const faint = this.isFaint(this.pickerTarget.value)

    chip.style.backgroundColor = this.pickerTarget.value
    chip.classList.toggle("text-ink-800", faint)
    chip.classList.toggle("text-surface-50", !faint)
  }

  isFaint(color) {
    return this.contrast(color, this.backgroundValue) < this.minContrastValue
  }

  get color() {
    const chosen = this.optionTargets.find((option) => option.checked)
    return (chosen === this.customTarget ? this.pickerTarget.value : chosen.value).toUpperCase()
  }

  // Same sum as Category::Color.contrast
  contrast(one, other) {
    const [ darker, lighter ] = [ this.luminance(one), this.luminance(other) ].sort((a, b) => a - b)
    return (lighter + 0.05) / (darker + 0.05)
  }

  luminance(color) {
    const [ red, green, blue ] = [ 1, 3, 5 ].map((start) => {
      const value = parseInt(color.slice(start, start + 2), 16) / 255
      return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4
    })
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue
  }
}
