import { Controller } from "@hotwired/stimulus"

// Live feedback for the password rules. The server is the authority: it re-checks
// everything, including the common-password list that isn't shipped to the browser.
export default class extends Controller {
  static targets = [ "password", "confirmation", "email", "rule" ]
  static values = { minLength: Number, emailName: String }

  connect() {
    this.check()
  }

  check() {
    const password = this.passwordTarget.value
    const confirmation = this.hasConfirmationTarget ? this.confirmationTarget.value : ""
    const emailName = this.hasEmailTarget ? this.emailTarget.value.split("@")[0].toLowerCase() : this.emailNameValue

    const results = {
      length: password.length >= this.minLengthValue,
      email: password.length > 0 && !(emailName.length >= 4 && password.toLowerCase().includes(emailName)),
      match: password.length > 0 && password === confirmation
    }

    this.ruleTargets.forEach((rule) => {
      const met = results[rule.dataset.rule]
      rule.classList.toggle("text-primary-700", met)
      rule.classList.toggle("text-ink-400", !met)
      rule.querySelector("[data-icon]").textContent = met ? "✓" : "•"
    })
  }
}
