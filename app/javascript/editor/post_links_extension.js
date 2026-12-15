import * as Lexxy from "lexxy"

const SEARCH_ICON = icon("m21 21-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z")
const BACK_ICON = icon("M15 19l-7-7 7-7")

// Adds a post search to Lexxy's link dialog, driven by post_links_controller.js.
export default class PostLinksExtension extends Lexxy.Extension {
  initializeToolbar(lexxyToolbar) {
    const dropdown = lexxyToolbar.querySelector("lexxy-link-dropdown")
    if (!dropdown || dropdown.querySelector("turbo-frame")) return

    const trigger = dropdown.querySelector("[data-dropdown-trigger]")
    const panel = dropdown.querySelector("[data-dropdown-panel]")
    const actions = panel.querySelector(".lexxy-editor__toolbar-dropdown-actions")

    trigger.dataset.action = "click->post-links#reset:capture"
    panel.querySelector("input").dataset.postLinksTarget = "url"
    actions.dataset.postLinksTarget = "actions"

    actions.insertAdjacentHTML("beforeend", `
      <button type="button" class="lexxy-link-icon" title="Find a post" aria-label="Find a post" data-action="post-links#find">${SEARCH_ICON}</button>
    `)
    panel.insertAdjacentHTML("beforeend", `
      <div class="lexxy-post-search" data-post-links-target="search" data-action="keydown.down->post-links#next:prevent:stop keydown.up->post-links#previous:prevent:stop keydown.esc->post-links#back:prevent:stop" hidden>
        <button type="button" class="lexxy-link-icon" title="Back to URL" aria-label="Back to URL" data-action="post-links#back">${BACK_ICON}</button>
        <input type="text" class="input" autocomplete="off" placeholder="Search your posts…" aria-label="Search your posts" data-post-links-target="input" data-action="input->post-links#search keydown.enter->post-links#linkFirst:prevent:stop">
        <turbo-frame id="post_links" data-post-links-target="frame" data-action="turbo:frame-load->post-links#linkFirstWhenAsked"></turbo-frame>
      </div>
    `)

    dropdown.dataset.controller = "post-links"
  }
}

function icon(path) {
  return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="${path}"/></svg>`
}
