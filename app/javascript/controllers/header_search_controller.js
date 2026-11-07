import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["details", "input"]

  open() {
    this.detailsTarget.open = true
  }

  close(event) {
    if (!this.detailsTarget.open) return
    if (event?.key === "Escape") this.inputTarget.focus()
    this.detailsTarget.open = false
  }

  closeOutside(event) {
    if (!this.element.contains(event.target)) this.close()
  }
}
