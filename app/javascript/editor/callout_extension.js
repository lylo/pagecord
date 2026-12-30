import * as Lexxy from "lexxy"
import {
  DEFAULT_CALLOUT_TYPE,
  TOOLBAR_CALLOUT_TYPES,
  CalloutNode,
  CalloutTitleNode,
  calloutLabel,
  $enforceCalloutShape,
  $isCalloutNode,
  $unwrapCallout,
  $wrapInCallout
} from "editor/callout_node"

const {
  $getSelection,
  $isRangeSelection,
  $findMatchingParent,
  $createParagraphNode,
  $getNodeByKey,
  KEY_ENTER_COMMAND,
  KEY_ARROW_DOWN_COMMAND,
  KEY_ARROW_UP_COMMAND,
  COMMAND_PRIORITY_LOW,
  COMMAND_PRIORITY_NORMAL
} = Lexxy.Lexical

const ICON = `<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg">
  <rect x="2" y="3" width="2.2" height="12" rx="1.1"/>
  <rect x="6.6" y="4.4" width="9.4" height="2" rx="1"/>
  <rect x="6.6" y="8.2" width="6.8" height="1.6" rx="0.8"/>
  <rect x="6.6" y="11.4" width="9.4" height="1.6" rx="0.8"/>
</svg>`

// Teaches Lexxy about Obsidian-style callouts: the nodes that make them survive a
// round trip through the editor, the keys that get you back out of one, a toolbar
// button that makes one, and a picker on the callout itself for the common types.
export default class CalloutExtension extends Lexxy.Extension {
  get enabled() {
    return this.editorElement.supportsRichText
  }

  // Lexxy derives the sanitizer's allowed tags from the editor's registered DOM
  // conversions, so registering CalloutNode is what permits <aside>. Only the
  // attributes need declaring here.
  get allowedElements() {
    return [
      { tag: "aside", attributes: [ "data-callout" ] },
      { tag: "p", attributes: [ "data-callout-title" ] }
    ]
  }

  get lexicalExtension() {
    return this.defineExtension({
      name: "pagecord/callouts",
      nodes: [ CalloutNode, CalloutTitleNode ],
      register(editor) {
        const teardowns = [
          editor.registerNodeTransform(CalloutNode, $enforceCalloutShape),
          editor.registerCommand("insertCallout", $toggleCallout, COMMAND_PRIORITY_NORMAL),
          editor.registerCommand(KEY_ENTER_COMMAND, $escapeOnEnter, COMMAND_PRIORITY_LOW),
          editor.registerCommand(KEY_ARROW_DOWN_COMMAND, $escapeDownwards, COMMAND_PRIORITY_LOW),
          editor.registerCommand(KEY_ARROW_UP_COMMAND, $escapeUpwards, COMMAND_PRIORITY_LOW)
        ]

        return () => teardowns.forEach((teardown) => teardown())
      }
    })
  }

  // A plain button rather than a dropdown, because only plain buttons can move
  // into the toolbar's overflow menu.
  initializeToolbar(lexxyToolbar) {
    const button = document.createElement("button")
    button.type = "button"
    button.name = "callout"
    button.title = "Callout"
    button.className = "lexxy-editor__toolbar-button"
    button.dataset.command = "insertCallout"
    button.innerHTML = ICON

    // The toolbar is a single tab stop: Lexxy sets every button to -1, but it does
    // that before extensions add theirs, so ours have to opt in.
    button.tabIndex = -1

    lexxyToolbar.querySelector("button[name=quote]").insertAdjacentElement("afterend", button)
  }

  get nodeControls() {
    const editor = this.editorElement.editor

    return [ { node: CalloutNode, create: ({ node }) => calloutTypePicker(editor, node.getKey()) } ]
  }
}

// Lexxy lays the picker over its callout, outside the editable text. It shows on
// the callout holding the caret, and mousedown is cancelled so that choosing a
// type leaves the caret, and so the picker, where it was.
function calloutTypePicker(editor, key) {
  const picker = document.createElement("div")
  picker.className = "lexxy-callout-types"
  picker.innerHTML = TOOLBAR_CALLOUT_TYPES.map(calloutTypeItem).join("")

  picker.addEventListener("mousedown", (event) => event.preventDefault())
  picker.addEventListener("click", ({ target }) => {
    if (target.value) editor.update(() => $getNodeByKey(key)?.setCalloutType(target.value))
  })

  const $refresh = () => {
    const callout = $getNodeByKey(key)

    picker.hidden = !callout?.is($calloutAtCaret())
    for (const item of picker.children) item.setAttribute("aria-pressed", item.value === callout?.getCalloutType())
  }
  $refresh()

  return { element: picker, dispose: editor.registerUpdateListener(({ editorState }) => editorState.read($refresh)) }
}

// data-callout on the button resolves --callout-color from the same mapping the
// rendered callouts use, so the swatches never drift from the real colours.
// The type name is the tooltip rather than a label, to keep the row compact.
function calloutTypeItem(calloutType) {
  const label = calloutLabel(calloutType)

  return `<button type="button" value="${calloutType}" data-callout="${calloutType}" title="${label}" aria-label="${label}"></button>`
}

function $calloutAtCaret() {
  const selection = $getSelection()

  return $isRangeSelection(selection) ? $findMatchingParent(selection.anchor.getNode(), $isCalloutNode) : null
}

// Operating on every selected top-level element mirrors Lexxy's quote toggle:
// a multi-block selection becomes one callout, and selected callouts are
// unwrapped together.
function $toggleCallout() {
  const selection = $getSelection()
  if (!$isRangeSelection(selection)) return false

  const callouts = $selectedCallouts(selection)

  if (callouts.length > 0) {
    callouts.forEach((callout) => $unwrapCallout(callout))
  } else {
    const elements = $topLevelElementsInSelection(selection)
    if (elements.length > 0) $wrapInCallout(elements, DEFAULT_CALLOUT_TYPE)
  }

  return true
}

// The callout is a shadow root, so getTopLevelElement stops at its boundary and
// never returns the callout itself; find enclosing callouts by walking up.
function $selectedCallouts(selection) {
  const callouts = new Set()

  for (const node of selection.getNodes()) {
    const callout = $findMatchingParent(node, $isCalloutNode)
    if (callout) callouts.add(callout)
  }

  return Array.from(callouts)
}

function $topLevelElementsInSelection(selection) {
  const elements = new Set()

  for (const node of selection.getNodes()) {
    const element = node.getTopLevelElement()
    if (element) elements.add(element)
  }

  return Array.from(elements)
}

// The block the caret sits in, but only when it is a direct child of a callout.
// Walking the ancestors handles carets inside nested nodes such as links.
function $currentBlockInCallout() {
  const selection = $getSelection()
  if (!$isRangeSelection(selection) || !selection.isCollapsed()) return null

  return $findMatchingParent(selection.anchor.getNode(), (node) => $isCalloutNode(node.getParent()))
}

// Enter on an empty last line leaves the callout, the way lists and quotes do.
function $escapeOnEnter(event) {
  const block = $currentBlockInCallout()
  if (!block || block.getNextSibling() || block.getTextContentSize() > 0) return false

  const callout = block.getParent()
  const paragraph = $createParagraphNode()

  callout.insertAfter(paragraph)
  block.remove()
  if (callout.isEmpty()) callout.remove()
  paragraph.select()

  event?.preventDefault()
  return true
}

// Arrow keys only need help at the very start or end of the document, where there
// is no adjacent block for the caret to move into. Everywhere else this returns
// false and Lexical moves the caret itself.
function $escapeDownwards() {
  return $escapeVertically("getNextSibling", "insertAfter")
}

function $escapeUpwards() {
  return $escapeVertically("getPreviousSibling", "insertBefore")
}

function $escapeVertically(sibling, insert) {
  const block = $currentBlockInCallout()
  if (!block || block[sibling]()) return false

  const callout = block.getParent()
  if (callout[sibling]()) return false

  const paragraph = $createParagraphNode()
  callout[insert](paragraph)
  paragraph.select()

  return true
}
