import { Controller } from "@hotwired/stimulus"

// The browser closes a popover on Esc or on a click outside, but not when the focus moves on to the page behind it.
export default class extends Controller {
  static targets = [ "popover" ]

  leave({ relatedTarget }) {
    if (relatedTarget && !this.element.contains(relatedTarget)) this.popoverTarget.hidePopover()
  }
}
