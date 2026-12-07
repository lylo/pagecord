import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "page", "bar", "close" ]
  static values = { year: Number }

  connect() {
    this.index = 0
    this.show()
  }

  press() {
    this.pressedAt ??= performance.now()
    this.element.toggleAttribute("data-held", true)
  }

  release() {
    this.releasedAfter = performance.now() - this.pressedAt
    this.pressedAt = null
    this.element.toggleAttribute("data-held", false)
  }

  advance(event) {
    if (event.target.closest("a, button") || this.releasedAfter > 300) return

    const { left, width } = this.element.getBoundingClientRect()
    event.clientX - left < width / 3 ? this.previous() : this.next()
  }

  next() {
    if (this.index < this.pageTargets.length - 1) {
      this.index++
      this.show()
    } else {
      this.close()
    }
  }

  previous() {
    if (this.index > 0) {
      this.index--
      this.show()
    }
  }

  close() {
    this.closeTarget.click()
  }

  async save() {
    const page = this.pageTargets[this.index]
    const blob = await this.#image(page).catch(() => this.#image(page, { photos: false })).catch(() => null)
    if (!blob) return

    const file = new File([ blob ], `pagecord-annual-${this.yearValue}.png`, { type: "image/png" })

    if (matchMedia("(pointer: coarse)").matches && navigator.canShare?.({ files: [ file ] })) {
      const shared = await navigator.share({ files: [ file ] }).then(() => true, (error) => error.name === "AbortError")
      if (shared) return
    }

    const link = Object.assign(document.createElement("a"), { href: URL.createObjectURL(file), download: file.name })
    link.click()
    URL.revokeObjectURL(link.href)
  }

  show() {
    const page = this.pageTargets[this.index]
    const last = this.index === this.pageTargets.length - 1
    const autoplay = !matchMedia("(prefers-reduced-motion: reduce)").matches

    this.pageTargets.forEach((target) => target.classList.toggle("annual-current", target === page))
    this.element.dataset.tone = page.dataset.tone || "light"
    this.element.toggleAttribute("data-first", this.index === 0)
    this.element.toggleAttribute("data-last", last)

    this.barTargets.forEach((bar, index) => {
      bar.classList.remove("annual-playing")
      bar.classList.toggle("annual-done", index < this.index || (index === this.index && !autoplay))
      bar.onanimationend = null
    })

    if (!last && autoplay) {
      const bar = this.barTargets[this.index]
      void bar.offsetWidth
      bar.classList.add("annual-playing")
      bar.onanimationend = () => this.next()
    }
  }

  // A photo from another origin taints the canvas, and exporting it then throws.
  async #image(page, { photos = true } = {}) {
    const canvas = await this.#draw(page, photos)
    return new Promise((resolve) => canvas.toBlob(resolve, "image/png"))
  }

  // Redraws the page on a canvas from where the browser laid each element out.
  async #draw(page, photos) {
    const frame = page.getBoundingClientRect()
    const scale = 1080 / frame.width
    const canvas = Object.assign(document.createElement("canvas"), { width: 1080, height: Math.round(frame.height * scale) })
    const context = canvas.getContext("2d")

    context.scale(scale, scale)
    context.translate(-frame.left, -frame.top)
    context.fillStyle = getComputedStyle(page).backgroundColor
    context.fillRect(frame.left, frame.top, frame.width, frame.height)

    for (const element of page.querySelectorAll("*")) {
      const style = getComputedStyle(element)
      const box = element.getBoundingClientRect()

      context.globalAlpha = 1
      for (let parent = element; parent !== page; parent = parent.parentElement) context.globalAlpha *= getComputedStyle(parent).opacity

      if (element instanceof HTMLImageElement) {
        this.#drawPhoto(context, element, style, box, photos)
      } else if (element instanceof SVGSVGElement) {
        await this.#drawMark(context, element, style, box)
      } else {
        if (style.backgroundColor !== "rgba(0, 0, 0, 0)") {
          const radius = parseFloat(style.borderRadius) || 0
          context.fillStyle = style.backgroundColor
          context.beginPath()
          context.roundRect(box.left, box.top, box.width, box.height, style.borderRadius.endsWith("%") ? box.width * radius / 100 : radius)
          context.fill()
        }
        if (parseFloat(style.borderTopWidth)) {
          context.fillStyle = style.borderTopColor
          context.fillRect(box.left, box.top, box.width, parseFloat(style.borderTopWidth))
        }
        element.childNodes.forEach((node) => { if (node.nodeType === Node.TEXT_NODE) this.#drawText(context, node, style) })
      }
    }

    return canvas
  }

  #drawPhoto(context, image, style, box, photos) {
    const [ , ring, spread ] = style.boxShadow.match(/^(.*\)) 0px 0px 0px ([\d.]+)px$/) || []
    const circle = (radius) => {
      context.beginPath()
      context.arc(box.left + box.width / 2, box.top + box.height / 2, radius, 0, Math.PI * 2)
    }

    if (ring) {
      context.fillStyle = ring
      circle(box.width / 2 + parseFloat(spread))
      context.fill()
    }

    if (!photos) return

    context.save()
    circle(box.width / 2)
    context.clip()
    context.drawImage(image, box.left, box.top, box.width, box.height)
    context.restore()
  }

  async #drawMark(context, svg, style, box) {
    const copy = svg.cloneNode(true)
    copy.querySelectorAll("path").forEach((path) => path.style.fill = style.color)

    const image = new Image()
    image.src = `data:image/svg+xml,${encodeURIComponent(new XMLSerializer().serializeToString(copy))}`
    await image.decode()
    context.drawImage(image, box.left, box.top, box.width, box.height)
  }

  #drawText(context, node, style) {
    const range = document.createRange()
    const clippedBelow = node.parentElement.getBoundingClientRect().bottom

    context.font = `${style.fontStyle} ${style.fontWeight} ${style.fontSize} ${style.fontFamily}`
    context.fillStyle = style.color
    context.letterSpacing = style.letterSpacing === "normal" ? "0px" : style.letterSpacing

    const drawRun = (start, end) => {
      range.setStart(node, start)
      range.setEnd(node, end)
      const rects = [ ...range.getClientRects() ].filter((rect) => rect.width)

      if (rects.length > 1 && end - start > 1) {
        for (let index = start; index < end; index++) drawRun(index, index + 1)
      } else if (rects[0] && rects[0].top < clippedBelow) {
        const text = style.textTransform === "uppercase" ? node.data.slice(start, end).toUpperCase() : node.data.slice(start, end)
        context.fillText(text, rects[0].left, rects[0].top + context.measureText(text).fontBoundingBoxAscent)
      }
    }

    const perCharacter = style.letterSpacing !== "normal" && !("letterSpacing" in context)

    for (const word of node.data.matchAll(/\S+/g)) {
      if (perCharacter) {
        for (let index = word.index; index < word.index + word[0].length; index++) drawRun(index, index + 1)
      } else {
        drawRun(word.index, word.index + word[0].length)
      }
    }
  }
}
