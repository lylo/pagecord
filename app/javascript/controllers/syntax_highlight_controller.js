import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  async connect() {
    if (document.querySelector("pre[data-language]")) {
      const { highlightCode } = await import("lexxy")
      highlightCode()
    }
  }
}
