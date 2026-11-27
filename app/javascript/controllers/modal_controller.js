import { Controller } from "@hotwired/stimulus"

// Drives a native <dialog>: showModal() already gives Esc to close, focus trapping and the backdrop.
export default class extends Controller {
  static targets = ["dialog"]

  open() {
    this.dialogTarget.showModal()
  }

  close() {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  // Failed validations answer 422, so the dialog stays open showing the errors
  closeOnSuccess(event) {
    if (event.detail.success) this.close()
  }
}
