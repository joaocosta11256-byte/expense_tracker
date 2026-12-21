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
    this.settle(false)
    if (window.Turbo.config.forms.confirm === this.ask) delete window.Turbo.config.forms.confirm
  }

  ask(message, _form, submitter) {
    if (this.resolve) return Promise.resolve(false)

    return new Promise((resolve) => {
      this.resolve = resolve
      // textContent, never innerHTML: the message holds descriptions and names typed by the user
      this.titleTarget.textContent = submitter?.dataset.confirmTitle || "Are you sure?"
      this.messageTarget.textContent = message
      this.element.showModal()
    })
  }

  confirm() {
    this.settle(true)
    this.element.close()
  }

  cancel() {
    this.settle(false)
    if (this.element.open) this.element.close()
  }

  // Esc. Settled here and not on "close": that event is queued, so a late one could answer the next question
  dismiss() {
    this.settle(false)
  }

  // The dialog has no padding of its own, so a click on the dialog element itself is a click on the backdrop
  backdrop(event) {
    if (event.target === this.element) this.cancel()
  }

  settle(answer) {
    const resolve = this.resolve
    this.resolve = null
    if (resolve) resolve(answer)
  }
}
