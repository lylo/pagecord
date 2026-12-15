import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["url", "actions", "search", "input", "frame", "option"]

  disconnect() {
    clearTimeout(this.timeout)
  }

  find() {
    this.#toggleSearch(true)
    this.load()
    this.inputTarget.focus()
  }

  back() {
    this.reset()
    this.urlTarget.focus()
  }

  reset() {
    this.#toggleSearch(false)
    this.inputTarget.value = ""
    this.linkFirstWhenLoaded = false
  }

  search() {
    this.linkFirstWhenLoaded = false
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => this.load(), 200)
  }

  load() {
    clearTimeout(this.timeout)
    this.frameTarget.src = `/app/posts/links?${new URLSearchParams({ search: this.inputTarget.value.trim() })}`
  }

  linkFirst() {
    if (this.inputTarget.value.trim() === "") return

    this.linkFirstWhenLoaded = true
    this.load()
  }

  linkFirstWhenAsked() {
    if (this.linkFirstWhenLoaded && this.element.isOpen && this.hasOptionTarget) this.optionTarget.click()
    this.linkFirstWhenLoaded = false
  }

  next() {
    const index = this.optionTargets.indexOf(document.activeElement)
    this.optionTargets[index + 1]?.focus()
  }

  previous() {
    const index = this.optionTargets.indexOf(document.activeElement)
    index > 0 ? this.optionTargets[index - 1].focus() : this.inputTarget.focus()
  }

  link({ currentTarget: { dataset: { url, title } } }) {
    if (this.#nothingToLink) {
      const link = document.createElement("a")
      link.href = url
      link.textContent = title
      this.element.editorElement.contents.insertHtml(link.outerHTML)
    } else {
      this.element.editor.dispatchCommand("link", url)
    }

    this.element.close()
  }

  #toggleSearch(searching) {
    this.urlTarget.disabled = searching
    this.urlTarget.hidden = searching
    this.actionsTarget.hidden = searching
    this.searchTarget.hidden = !searching
  }

  get #nothingToLink() {
    const { contents, selection, editor } = this.element.editorElement
    return !contents.hasSelectedText() && editor.read(() => !selection.linkUrl && !selection.hasLinkableAttachment)
  }
}
