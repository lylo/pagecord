import { Controller } from "@hotwired/stimulus"

// Opens a post's comments at the one named in the address
export default class extends Controller {
  static values = { url: String }

  connect() {
    if (!location.hash.startsWith("#comment-")) return

    this.anchor = location.hash.slice(1)
    this.element.src = this.urlValue
  }

  find() {
    if (!this.anchor) return

    const comment = document.getElementById(this.anchor)
    const more = this.element.querySelector(".comments-more")

    if (comment || !more) {
      this.anchor = null
      comment?.scrollIntoView()
    } else {
      more.click()
    }
  }
}
