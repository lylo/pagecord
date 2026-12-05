import { Controller } from "@hotwired/stimulus"

// #pagecord-ignore-my-visits and #pagecord-count-my-visits are also written in app/views/app/analytics/index.html.erb, app/views/app/shared/help/_own_visits_content.html.erb and docs/help-guide/analytics.md
const IGNORE_OWN_VISITS = { "#pagecord-ignore-my-visits": true, "#pagecord-count-my-visits": false }
const KEY = "pagecord_ignore_my_visits"

export default class extends Controller {
  static values = {
    pth: String,
    postToken: String
  }

  connect() {
    this.ignoreOwnVisits()
    this.pv()
  }

  ignoreOwnVisits() {
    const ignore = IGNORE_OWN_VISITS[window.location.hash]
    if (ignore === undefined) return

    history.replaceState(history.state, "", window.location.pathname + window.location.search)

    try {
      ignore ? localStorage.setItem(KEY, "1") : localStorage.removeItem(KEY)
    } catch (_) {
      return
    }
    this.notify(ignore ? "Your own visits from this browser will no longer be counted." : "Your visits from this browser are being counted again.")
  }

  pv() {
    if (this.ownVisitsIgnored || !navigator.sendBeacon) return

    const data = {
      path: window.location.pathname + window.location.search
    }
    if (this.postTokenValue) data.post_token = this.postTokenValue
    if (document.referrer) data.referrer = document.referrer

    try {
      const blob = new Blob([JSON.stringify(data)], { type: 'application/json' })
      navigator.sendBeacon(this.pthValue, blob)
    } catch (_) {}
  }

  notify(message) {
    const notice = document.createElement("p")
    notice.className = "visit-notice"
    notice.textContent = message
    this.element.replaceChildren(notice)
    setTimeout(() => notice.remove(), 6000)
  }

  get ownVisitsIgnored() {
    try {
      return localStorage.getItem(KEY) === "1"
    } catch (_) {
      return false
    }
  }
}
