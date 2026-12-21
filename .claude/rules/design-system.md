---
paths:
  - "app/views/**/*"
  - "app/helpers/**/*"
  - "app/assets/tailwind/**/*"
---

# Design system

For app and admin views. Blog views don't use it: they have semantic classes in `blogs.css`, no Tailwind.

`app/assets/tailwind/application.css` holds the colours and `components.css` the components; read them for what exists. A view adds only layout modifiers to a component class and never restates its colours, borders, padding or states. After changing either file, the design.pagecord.com page needs regenerating (`design-system/generate` in `pagecord-ops`).

Follow the treatment already used on Posts, Comments and Settings before inventing a new one.

## Layout

- **The sheet is the only bordered container.** Inside it, divide sections with edge-to-edge hairlines and soft fills. Inputs and option cards keep their borders, and the Settings index cards are a deliberate exception. A page lays out several sheets with `content_for :sheets`.
- **Order on a screen**: a `sheet-header` only when it has a breadcrumb or tools such as search and sort to hold; then a `page-title`; then, where there are actions, a control row with the primary action and a `btn-group` for any exclusive choice; then a `sheet-divider` and the content.
- Breadcrumbs root at the nav section and are omitted where a nav tab already goes to the same place, as in the editors.
- **Settings sections** are headed by a `sheet-band` through `settings_section`. In the first sheet it sits below the page title; later sheets open with it. List screens use the `btn-group` instead, with a count `pill` on each item.
- **Spacing**: sheet body 32px, header row 16px, a row in a divided list 20px, 24px either side of a section rule. Tab panels 24px above, 32px below. In forms: label to field 8px, field to field 16px, group to group or buttons 24px.
- **Blank slates** are centred in the sheet: a heading and a line of copy over the primary action, never a floating box.
- **Row hover**: soft fill, title underlines, icons brighten. Divided rows fill full-bleed (`sheet-bleed`); compact rows fill an inset rounded strip.
- Exclusive choices with a description are `option-card`s. Destructive actions always use `btn-danger`. Columns of numbers are end-aligned with `tabular-nums`.

## Colour

- Use the role classes (`text-strong`, `text-body`, `text-muted`, `text-danger`, `bg-surface`, `border-line`, `text-on-accent`), which carry their own dark values. Add a `dark:` variant or a `slate-*` step only where no role fits. `slate-*` is Pagecord's own scale; don't use `zinc`, `stone` or `gray`.
- The accent is the only brand colour; never write its hex in a view. `pagecord-accent` is for selected borders and tints, `pagecord-accent-strong` for buttons, small labels, bars, chart lines and large text.
- `red` is danger, `amber` warning, `sky` information, `emerald` success. Never signal anything by colour alone.
- Text needs 4.5:1 against what is behind it; large text, chart lines and focus outlines 3:1. White on `pagecord-accent-strong` is a deliberate exception at 3:1. Small text is never the accent, though a link may turn `pagecord-accent-strong` on hover. In light mode `slate-400` is for icons and placeholders, never words.
- Never set a placeholder colour in a view. The editor's is in `lexxy-editor-overrides.css`, to beat Lexxy's own.

## Exceptions

- **Admin** is the same system at `max-w-6xl`: each page wraps itself in a `sheet`, tables sit in `.sheet-table`, and status labels use `badge(text, tone)`.
- **The Annual** has its own stylesheets, palette and display face, not Tailwind or the accent.
