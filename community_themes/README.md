# Community themes

Designs for Pagecord blogs, shown at https://pagecord.com/themes.

Each folder is one theme: `theme.yml` (name, author, description, its position on the page, the layout it expects and the colours of its row on the page), `theme.css`, which sets everything else including colours, font and width, and `screenshot.webp`, 1600px wide. Submitted themes are CSS only; a theme by Pagecord may also carry `body.html`, a script for subscribers to paste into their body code.

Every theme is MIT licensed, copyright its author as named in `theme.yml`, and served with that credit at the top of its CSS. This folder is not covered by the Pagecord Licence.

Themes are submitted by opening a "Share a theme" issue or by email, and are reviewed and committed here by Pagecord. Pull requests for themes aren't accepted.

## What a theme has to cover

Check each of these with likes, comments, reply by email and email subscriptions all turned on, in light and dark mode:

- **Header**: `.blog-title`, `.avatar`, `.bio`, `nav`, the subscribe form in `header`, and `header hr`.
- **Posts**: `h1.post-title`, `.post-body` (images, galleries, code, quotes, callouts), `.post-date`, `.tags-container`, and the like, comment and reply icons in `.post-actions`. A liked heart is painted red by an inline style, so recolouring it takes `.upvote-heart[style]` with `!important`.
- **Subscribe forms**: one in the header, centred, and one after a post on the post page (`.blog > .email-subscriber-form`), which needs space above it. Open the comments before judging it: they end in a rule of their own, so a rule above the form doubles up. Both use `.email-form-container`, `.form-fieldset`, `.email-input` and a submit button joined to the input. Submitting swaps the form for a `.subscription-message`, centred; a theme that aligns the form elsewhere has to align that too.
- **Comments**: `.comments-heading`, `.comment-form`, `.comment-notice` (shown after posting), `.comment-date`, and the author's reply, `.comment-by-author` with its `.comment-badge`.
- **Reply by email**: the form at `/<post>/replies/new` (`.reply-form`, including its `.btn-cancel` link) and the page after sending (`.reply-sent`, whose back button has its own colours).
- **Pages**: a page using every dynamic variable (`{{ posts }}` in each style, `{{ posts_by_year }}`, `{{ tags }}`, `{{ search }}`, `{{ email_subscription }}`, `{{ contact_form }}`). Links in pages are medium weight and underlined, and that reaches embedded lists and cards: cards already reset it. Headings written in a page need the theme's heading face.
- **Layouts**: Stream, Title and Cards, whichever the theme names. Card titles, summaries, dates and the Read more badge are separate classes from a post's.
- **Search and tag pages**: results use the Title layout's `.posts-titles` list under a `.tag-filter-notice` box, whatever layout the blog uses.
- **Avatar**: resize `.avatar` as well as its image, or the default 4rem box stays and shifts it, and make the image `display: block`, or the line box adds a few pixels below it and the name sits low.
- **Private blog login**: a password input and button in `.private-blog-login`.
- **Forms in general**: every `.form` gets a tinted panel, rounded inputs and a filled button by default. Retheming them is easiest through the variables: `--color-input-bg`, `--color-input-border`, `--color-input-focus`, `--color-placeholder`, `--color-button-bg`, `--color-button-hover`, `--color-button-text`. Check the focus state: the email input's right border is set separately.

Leave the width to the blog's own setting. Set `--content-width-narrow`, `--content-width-standard` and `--content-width-wide` on `body[data-theme]`, with the design at Standard, rather than giving `.blog-container` a `max-width`: that would make the Narrow, Standard and Wide choice in Appearance do nothing.

Set colours on `body[data-theme]`. The default Base colour scheme doesn't derive its colours from `--theme-text` and `--theme-bg` but pins them to slate, so a theme that sets only `--theme-*` still gets slate headings, dates and borders on Base. Set `--color-text-heading`, `--color-text-muted`, `--color-text-light`, `--color-text-disabled`, `--color-accent-hover`, `--color-border`, `--color-bg-subtle` and `--color-bg-elevated` as well. Keep `--color-text-muted` readable: blockquotes, captions and callouts use it, so make dates faint with their own rule instead.
