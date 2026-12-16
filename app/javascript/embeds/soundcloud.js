import MediaSite from "media_site"

class SoundCloud extends MediaSite {
  constructor() {
    super(
      /^https:\/\/(www\.|m\.)?soundcloud\.com\/./,

      async (url) => {
        try {
          const response = await fetch(`https://soundcloud.com/oembed?format=json&url=${encodeURIComponent(url)}`)
          if (!response.ok) return null
          const { html } = await response.json()
          const player = new DOMParser().parseFromString(html, "text/html").querySelector("iframe")
          return player.src.replace("visual=true", "visual=false")
        } catch {
          return null
        }
      },

      (embedUrl) => {
        const iframe = document.createElement("iframe")
        iframe.src = embedUrl
        iframe.width = "100%"
        iframe.height = embedUrl.includes("%2Ftracks%2F") ? "166" : "450"
        iframe.allow = "autoplay"
        iframe.loading = "lazy"
        iframe.style.border = "none"
        iframe.style.maxWidth = "660px"
        iframe.style.marginInline = "auto"
        return iframe
      }
    )
  }
}

export default SoundCloud
