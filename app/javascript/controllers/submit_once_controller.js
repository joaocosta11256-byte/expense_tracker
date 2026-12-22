import { Controller } from "@hotwired/stimulus"

// For forms outside Turbo, which would disable the button by itself
export default class extends Controller {
  guard(event) {
    if (this.submitted) event.preventDefault()
    this.submitted = true
  }

  // The back button can restore the page as it was left
  reset() {
    this.submitted = false
  }
}
