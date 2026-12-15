import { Controller } from "@hotwired/stimulus"
import * as Lexxy from "lexxy"

const { $getSelection, $isRangeSelection } = Lexxy.Lexical

export default class extends Controller {
  static targets = ["url", "actions", "search", "input", "frame", "results", "option"]
  static values = { url: String }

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

    const src = new URL(`${this.urlValue}?${new URLSearchParams({ search: this.#query })}`, location).href
    if (this.frameTarget.src !== src) this.frameTarget.src = src
  }

  linkFirst() {
    if (this.#query === "") return

    this.linkFirstWhenLoaded = true
    this.load()
    this.#linkFirstResult()
  }

  resultsTargetConnected() {
    this.#linkFirstResult()
  }

  next() {
    const index = this.optionTargets.indexOf(document.activeElement)
    this.optionTargets[index + 1]?.focus()
  }

  previous() {
    const index = this.optionTargets.indexOf(document.activeElement)
    index > 0 ? this.optionTargets[index - 1].focus() : this.inputTarget.focus()
  }

  link({ params: { url, title } }) {
    if (this.#atCaret) {
      this.#insertLink(url, title)
    } else {
      this.element.editor.dispatchCommand("link", url)
    }

    this.element.close()
  }

  // A disabled URL field can't fail validation and block the post from saving.
  #toggleSearch(searching) {
    this.urlTarget.disabled = searching
    this.urlTarget.hidden = searching
    this.actionsTarget.hidden = searching
    this.searchTarget.hidden = !searching
  }

  #linkFirstResult() {
    const isCurrent = this.hasResultsTarget && this.resultsTarget.dataset.search === this.#query
    if (!this.linkFirstWhenLoaded || !isCurrent || this.element.isClosed) return

    this.linkFirstWhenLoaded = false
    if (this.hasOptionTarget) this.optionTarget.click()
  }

  #insertLink(url, title) {
    const link = document.createElement("a")
    link.href = url
    link.textContent = title

    this.element.editorElement.contents.insertHtml(link.outerHTML)
  }

  // With nothing highlighted and no link to change, there is no text to link.
  get #atCaret() {
    return this.element.editor.getEditorState().read(() => {
      const selection = $getSelection()
      if (!selection) return true

      return $isRangeSelection(selection) && selection.isCollapsed() && !this.element.editorElement.selection.linkUrl
    })
  }

  get #query() {
    return this.inputTarget.value.trim()
  }
}
