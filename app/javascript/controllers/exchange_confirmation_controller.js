import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["proposal", "dialog", "heading", "preview", "send"]

  review(event) {
    const proposal = this.proposalTarget.value
    if (event.submitter === this.sendTarget && this.dialogTarget.open && proposal === this.previewTarget.textContent) {
      this.close()
      return
    }
    event.preventDefault()
    if (!this.element.reportValidity()) return
    this.previewTarget.textContent = proposal
    if (!this.dialogTarget.open) this.dialogTarget.showModal()
    this.headingTarget.focus()
  }

  edit() {
    this.close()
    this.proposalTarget.focus()
  }

  close() {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  disconnect() {
    this.close()
  }
}
