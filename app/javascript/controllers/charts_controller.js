import { Controller } from "@hotwired/stimulus"

// Chartkick only cleans up on page changes, so charts replaced by a Turbo Stream stayed in memory.
// By then their ids already belong to the new charts: the canvas is what tells them apart.
export default class extends Controller {
  disconnect() {
    this.element.querySelectorAll("canvas").forEach((canvas) => window.Chart.getChart(canvas)?.destroy())
  }
}
