import { Controller } from "@hotwired/stimulus"

// Submits the surrounding form when a field changes (replaces an inline onchange, which the CSP blocks).
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
