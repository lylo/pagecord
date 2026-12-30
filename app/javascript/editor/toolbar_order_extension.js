import * as Lexxy from "lexxy"

// Lexxy's toolbar order is fixed in its default template, and extensions append
// their buttons wherever they like, so left alone the bar ends up grouped by
// whoever added what rather than by what an author reaches for.
//
// The order doubles as a priority list. Lexxy reclaims width by moving the last
// overflowable buttons into the "…" menu, so whatever sits at the end here is
// what disappears first when the bar is cramped.
//
// Two things constrain it. Only direct-child <button> elements can overflow, so
// the dropdown controls (headings, highlight, link) hold their width wherever
// they sit; and image carries data-prevent-overflow, so it never moves.
const GROUPS = [
  [ "image" ],
  [ "bold", "italic" ],
  [ "format", "link" ],
  [ "unordered-list", "ordered-list" ],
  [ "quote", "callout", "footnote", "code" ],
  [ "divider", "file", "table" ],
  [ "highlight", "strikethrough", "underline" ]
]

export default class ToolbarOrderExtension extends Lexxy.Extension {
  get enabled() {
    return this.editorElement.supportsRichText
  }

  // Registered last so the buttons the other extensions add are already present.
  // Reordering existing children is idempotent, which matters because Lexxy calls
  // this again whenever the editor reconnects.
  initializeToolbar(lexxyToolbar) {
    const ordered = GROUPS.flatMap((names) => {
      const controls = names.map((name) => lexxyToolbar.querySelector(`[name="${name}"]`)).filter(Boolean)
      controls.forEach((control) => control.classList.toggle("lexxy-editor__toolbar-group-end", control === controls.at(-1)))

      return controls.map((control) => toolbarItem(lexxyToolbar, control))
    })

    // Undo, redo and the overflow menu itself are left to fall out at the end in
    // the order the gem had them, so they keep their margin-inline-start: auto and
    // anything a future Lexxy release adds still lands somewhere sensible.
    const rest = Array.from(lexxyToolbar.children).filter((child) => !ordered.includes(child))

    lexxyToolbar.append(...ordered, ...rest)
  }
}

// Some controls are a bare button, others a custom element wrapping their trigger.
// Either way it is the toolbar's direct child that has to move.
function toolbarItem(lexxyToolbar, control) {
  let node = control
  while (node.parentElement !== lexxyToolbar) node = node.parentElement

  return node
}
