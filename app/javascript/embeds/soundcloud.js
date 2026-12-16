import MediaSite from "media_site"

const NOT_A_TRACK = [ "sets", "likes", "tracks", "albums", "reposts", "popular-tracks", "followers", "following", "comments" ]

class SoundCloud extends MediaSite {
  constructor() {
    super(
      new RegExp(`^https://(?:www\\.|m\\.)?soundcloud\\.com/[\\w-]+/(?:sets/[\\w-]+|(?!(?:${NOT_A_TRACK.join("|")})/?(?:[?#]|$))[\\w-]+)(?:/s-\\w+)?/?(?:[?#].*)?$`),

      async (url) => {
        const { origin, pathname } = new URL(url)
        const trackUrl = (origin + pathname).replace("//m.", "//").replace("//www.", "//")
        return `https://w.soundcloud.com/player/?url=${encodeURIComponent(trackUrl)}&visual=false&show_comments=false`
      },

      (embedUrl) => {
        const iframe = document.createElement("iframe")
        iframe.src = embedUrl
        iframe.width = "100%"
        iframe.height = embedUrl.includes("%2Fsets%2F") ? "450" : "166"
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
