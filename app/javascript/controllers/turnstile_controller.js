import { Controller } from "@hotwired/stimulus"

// Cloudflare's script draws the widgets on the page when it loads. This draws
// one that arrives afterwards, in a Turbo Frame.
export default class extends Controller {
  connect() {
    if (!window.turnstile || this.element.childElementCount) return

    const { sitekey, theme, appearance } = this.element.dataset
    this.widgetId = window.turnstile.render(this.element, { sitekey, theme, appearance })
  }

  disconnect() {
    if (this.widgetId) window.turnstile.remove(this.widgetId)
  }
}
