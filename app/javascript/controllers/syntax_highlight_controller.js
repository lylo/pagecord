import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  async connect() {
    if (this.element.querySelector("pre[data-language]")) {
      const { highlightCode } = await import("lexxy")
      highlightCode(this.element)
    }
  }
}
