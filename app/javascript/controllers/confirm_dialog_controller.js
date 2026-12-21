import { Controller } from "@hotwired/stimulus"

// Replaces the browser's confirm() for data-turbo-confirm. Turbo awaits the Promise this returns.
// The page body (and so this dialog) is replaced on every visit, hence connect/disconnect.
export default class extends Controller {
  static targets = [ "title", "message" ]

  connect() {
    this.ask = this.ask.bind(this)
    window.Turbo.config.forms.confirm = this.ask
  }

  disconnect() {
    if (window.Turbo.config.forms.confirm === this.ask) delete window.Turbo.config.forms.confirm
  }

  ask(message, _form, submitter) {
    if (this.element.open) return Promise.resolve(false)

    return new Promise((resolve) => {
      // textContent, never innerHTML: the message holds descriptions and names typed by the user
      this.titleTarget.textContent = submitter?.dataset.confirmTitle || "Are you sure?"
      this.messageTarget.textContent = message
      // Esc leaves the previous returnValue in place
      this.element.returnValue = ""
      this.element.addEventListener("close", () => resolve(this.element.returnValue === "confirm"), { once: true })
      this.element.showModal()
    })
  }

  confirm() {
    this.element.close("confirm")
  }

  cancel() {
    if (this.element.open) this.element.close("cancel")
  }

  // The dialog has no padding of its own, so a click on the dialog element itself is a click on the backdrop
  backdrop(event) {
    if (event.target === this.element) this.cancel()
  }
}
