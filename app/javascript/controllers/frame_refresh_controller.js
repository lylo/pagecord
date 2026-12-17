import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["waiting"]
  static values = { url: String, interval: { type: Number, default: 2000 } }

  waitingTargetConnected() {
    this.timeout = setTimeout(() => this.refresh(), this.intervalValue)
  }

  waitingTargetDisconnected() {
    clearTimeout(this.timeout)
  }

  refresh() {
    this.element.getAttribute("src") === this.urlValue ? this.element.reload() : (this.element.src = this.urlValue)
  }

  keep(event) {
    event.preventDefault()
  }
}
