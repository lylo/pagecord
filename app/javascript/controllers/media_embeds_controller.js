import { Controller } from "@hotwired/stimulus"
import { isEmbeddableLink, matchingSite, mediaSites } from "media_sites"

export default class extends Controller {
  connect() {
    this.mediaSites = mediaSites()
    this.replaceMediaLinks()
    this.embedBelowNotes()
  }

  async replaceMediaLinks() {
    const links = Array.from(this.element.querySelectorAll(".post-body a:not(.note-text a)")).filter(l => isEmbeddableLink(l, this.mediaSites))
    await Promise.all(links.map(link => this.processLink(link)))
  }

  async embedBelowNotes() {
    const notes = Array.from(this.element.querySelectorAll(".note-text"))
    await Promise.all(notes.map(noteText => this.embedBelow(noteText)))
  }

  async embedBelow(noteText) {
    const url = this.urlsIn(noteText).find(u => matchingSite(u, this.mediaSites))
    if (!url) return

    const media = await matchingSite(url, this.mediaSites).transform(url)
    if (!media || noteText.parentElement.querySelector(".note-embed")) return

    const embed = document.createElement("div")
    embed.className = "note-embed"
    embed.append(media)
    noteText.after(embed)

    const last = noteText.lastChild
    if (last.nodeName === "A") {
      if (last.getAttribute("href") === url) last.remove()
    } else if (last.textContent.endsWith(url)) {
      last.textContent = last.textContent.slice(0, -url.length)
    }
    if (!noteText.textContent.trim()) noteText.remove()
  }

  // A link's text is shortened, so only its href has the whole address.
  urlsIn(noteText) {
    return Array.from(noteText.childNodes).flatMap(node =>
      node.nodeName === "A" ? node.getAttribute("href") : node.textContent.match(/https?:\/\/\S+/g) || [])
  }

  async processLink(link) {
    const url = link.href

    for (const site of this.mediaSites) {
      if (site.regex.test(url)) {
        const iframe = await site.transform(url)
        if (iframe) {
          link.replaceWith(iframe)
          break // Stop after first successful match
        }
      }
    }
  }
}
