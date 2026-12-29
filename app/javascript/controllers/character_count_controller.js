import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "count", "submit"]
  static values = { max: Number }

  connect() {
    this.update()
  }

  update() {
    const length = [...this.inputTarget.value.trim().replace(/\s+/g, " ")].length
    const tooLong = length > this.maxValue

    this.countTarget.textContent = `${length}/${this.maxValue}`
    this.countTarget.setAttribute("aria-invalid", tooLong)
    this.submitTarget.disabled = length === 0 || tooLong
  }
}
