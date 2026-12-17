# AGENTS.md

Ruby on Rails blogging app (Pagecord). Ruby, CSS, YAML, JavaScript.

## Principles

- **Vanilla Rails**: No services, commands, or interactors. Private methods in controllers, rich domain models, concerns for shared behavior. See [Vanilla Rails is Plenty](https://dev.37signals.com/vanilla-rails-is-plenty/).
- **Minimal code**: Fewer lines when clarity is maintained. Simple over clever. No over-engineering or premature abstraction.
- **Reuse existing code**: Before adding a helper, predicate, query object, or host/routing check, search for an existing app concept that already expresses it. Prefer calling the existing method over duplicating the logic.
- **Idiomatic**: Follow Ruby and Rails conventions throughout. Fat models, skinny controllers, RESTful routes.
- **Jobs take records**: pass the Active Record object to `perform_later`, not its id. Active Job stores a reference and fetches the row again when the job runs. Most existing jobs still take an id; convert one when you're changing it anyway, and let it accept both for one deploy if it can be queued ahead or retried.
- **Model the event, not the mechanism**: when something happens to a record, give the model a method named for what happened and put the consequences inside it. A scheduled post going live is `Post#release`, which today touches the blog. Never name a method, callback or job after its plumbing (`touch_blog_at_release`, `TouchBlogJob`): if the name says "touch", "sync" or "refresh", look for the event behind it.
- **A capability is a concern**: its predicate, scopes, callbacks and methods live together in one concern named for the capability, as in `Post::Schedulable` (`scheduled?`, `released`, `release_later`, `release`) or Fizzy's `Card::Stallable`. Don't scatter them through the model.
- **Deferred work is `thing`, `thing_later` and a one-line job**: the model method does the work, `thing_later` queues the job, and the job only calls the method (`Post::ReleaseJob` is `post.release`). Jobs hold no queries or business logic. Act at the moment something happens rather than sweeping for it afterwards with a query that infers it from timestamps.
- **Default Rails baseline**: For Rails coding, refactoring, debugging, migrations, and review tasks, apply the `rails-best-practices-core` skill unless a more specific instruction conflicts.
- **Extractions must be paid for**: a new class, concern, or scope earns its place with a second caller, a net deletion, or a bug it fixes. Tidiness is not a payer; single-caller logic stays with its caller.
- **Refactoring plans are hypotheses**: verify each claimed fact and claimed benefit against the code before building it. A plan's confidence is not evidence.
- **Suggest refactorings**: When you spot something worth improving next to the work in hand, say so. Describe it and let it be chosen, rather than silently widening the change.

## State changes

- **A GET must be safe.** Never write state in response to a GET, not even to a cookie or the session. Turbo prefetches links on hover, so a `link_to` that writes a preference fires just by passing the cursor over it. This is easy to miss because curl and integration tests never hover: the server looks correct in every probe while every browser misbehaves.
- **Toggles are singular resources.** An on/off preference is `create`/`destroy` on a `resource`, reached with `button_to` – `App::Posts::DetailsController` and `resource :spotlight_exclusion` are the pattern. A preference with a value is `update` on a singular resource taking the value as a param – `App::Pages::SortOrdersController`.
- **`button_to` inside a flex or grid container needs `form_class: "contents"`**, or the generated `<form>` becomes the layout child and breaks the arrangement. Inactive buttons need `cursor-pointer`, which links get for free.
- **`session` vs `cookies.encrypted`**: the session *is* an encrypted cookie, so encryption is not the distinction – lifetime is. The session expires after a year and dies with `sign_out`, so anything that should be remembered indefinitely belongs in `cookies.permanent.encrypted`: display preferences such as `posts_info` and `pages_sort`. Reserve `session` for state that is genuinely scoped to being signed in, and `cookies.encrypted` without `permanent` for values needing their own schedule, such as `upgrade_banner_dismissed` reappearing after 14–30 days.
- Storing a preference as an explicit value both ways (`"on"` / `"off"`) avoids the `cookies.delete` branch that a single toggle endpoint needs to express "back to default".

## Code Style

- Use British English spelling in user-facing copy and documentation (for example, "capitalisation", not "capitalization")
- Double quotes for strings, not single quotes
- Use en-dashes (–), never em-dashes (—)
- Remove trailing whitespace
- Private methods indented one additional level (2 spaces) after `private`
- Prefer ternary operators over case statements for 2-option logic
- Use `inline_svg_tag "icons/name.svg"` for SVGs – never hardcode `<svg>` elements
- Avoid N+1 queries: use `.includes()`, `.eager_load()`, or `.preload()`

### Comments

Write almost none. Name things well and let the code speak. A comment is warranted
only when a future reader would otherwise make a mistake: a non-obvious coupling
between files, a constant that must be kept in step with something else, a
deliberate deviation from the obvious approach. One line, ideally.

Never write a comment that:

- restates what the line below it does
- explains why a decision was made, or argues for it
- narrates what would break if the code were changed
- answers a question that came up while writing it

When one is warranted, say plainly what the thing is for or how it works, in the
words you'd use explaining it to someone at the next desk: "a password protected
blog is unlocked by storing its digest in the access cookie". Not what it defends
against, not what happens to whom if it changes. If the method name already says
it, write nothing.

Use the plain name of the thing: the selector, the file, the property. Never a
label coined while writing ("bare classes", "the rail", "the guard") unless the
code already uses it. If you touch an existing comment, rewrite it to this
standard rather than adding to it.

If a change needed explaining, the explanation belongs in the commit message or
the pull request, where it is attached to the change rather than to the file
forever. Code review comments are not code comments.

For calibration, Fizzy (`~/dev/fizzy` on the Mac, `~/Dev/fizzy` on Linux) runs at
roughly 2.6% comment lines across its models and controllers, counting non-blank
lines, against Pagecord's 4.5%. Its longest comment warns that a constant must be
updated when a model is added – a trap the code genuinely can't express.

## JavaScript & Frontend

- **Importmaps** only (NOT npm/yarn/webpack). Add packages: `bin/importmap pin package-name`
- **Stimulus only**: Never inline `<script>` tags or vanilla JS in views. No jQuery.
- Use Stimulus targets (not `querySelector`), actions (`data-action`), and values for data passing
- **Keyboard shortcuts** are Stimulus keyboard actions on the element that owns them: `keydown.esc->inline-edit#cancel`, or `command_key_action("k", "search#open:prevent")` for a ⌘/Ctrl chord. Hold-Shift keys are `hotkey_options` plus `hotkey` on a button or link. Never add a `keydown` listener in `connect`
- Prefer existing Stimulus components (e.g., `stimulus-sortable`) over custom implementations
- Use Turbo Frames and Streams for dynamic updates

## CSS & Styling

- **App views**: Tailwind utility classes. Colours come from the roles in the Design System; add a `dark:` variant only where no role fits
- **Blog views**: Semantic CSS classes, NOT Tailwind. Layout: `layouts/blog.html.erb`. Typography uses `em` units for scaling.
- **Logical properties**: Prefer `margin-inline-start` over `margin-left` for RTL support
- Primary button colour: `btn-primary`, filled with `bg-pagecord-accent-strong`

## Design System

Every app page renders inside a **sheet**: a white surface on the tinted page
background. The sheet's parts are component classes in
`app/assets/tailwind/components.css`: `.sheet`, `.sheet-bleed`, `.sheet-header`,
`.sheet-band`, `.sheet-divider`, `.sheet-table`, `.page-title`, `.option-card`, `.option-radio`,
`.btn-icon`, and `.btn-group` with `.btn-group-item`. A view adds only layout modifiers to them (`justify-between`,
`py-5`, `flex-col`); it never restates their colours, borders or padding.

- **The sheet is the only bordered container.** Inside it, sections divide with
  edge-to-edge hairlines and soft fills; bordered panels are not used. Inputs keep
  their borders. The Settings index cards are a deliberate exception. A page can
  lay out several sheets by declaring `content_for :sheets`, which Settings does.
- **Every screen starts with a header row**: `sheet-header`, flush to the sheet's
  top edge with a hairline beneath. Breadcrumb or tabs on the left, actions on
  the right. It appears only when it has something to hold: a breadcrumb on a
  sub-page, or tools such as search and sort. Every screen then carries a
  `page-title`, and where it has actions a control row beneath: the primary
  action, a `btn-group` for any exclusive choice
  (Published/Drafts, Day/Month/Year, client-side panels), then a `sheet-divider`
  above the content. Breadcrumbs root at the nav section and are omitted where
  a nav tab already goes to the same place, as in the editors.
- **Full-bleed dividers**: rows carry `sheet-bleed` so the divider between them
  reaches the sheet's edges. A standalone rule is `sheet-divider`.
- **Spacing**: sheet body 32px, header row 16px, a row in a divided list 20px, a
  section boundary 24px either side of its rule, 24px below a tab strip. Tab
  panels are not rows: 24px above, 32px below.
- **Forms**: a label sits 8px above its field (`mb-2`), fields are 16px apart
  (`space-y-4`) and a group of fields is 24px from the next group or from its
  buttons (`space-y-6`). Columns of numbers are end-aligned with `tabular-nums`.
- **Section headings** in Settings are a `sheet-band` (shaded fill with a
  hairline beneath), rendered by `settings_section`. In the first sheet the band
  sits below the page title and its rule; every later sheet opens with it. On
  list screens the sections are the `btn-group` in the control row, each item
  carrying a count `pill`.
- **Choices are option cards**: an `option-card` label wrapping an `option-radio`
  (or a hidden one). See the export format, typeface, layout, width and email
  delivery choosers.
- **Blank slates** are centred in the sheet, a heading and a line of copy over
  the primary action (Posts, Pages, Comments). Never a box floating inside the
  sheet.
- **Buttons** are one height: filled variants carry a transparent border so they
  match outline ones. Destructive actions always use `btn-danger`. Hover, focus,
  pressed and disabled styles come with the class; don't add your own.
- **Placeholders** are set once in `components.css`; the editor's are in
  `lexxy-editor-overrides.css` so they beat Lexxy's own opacity. Never set a
  placeholder colour in a view.
- **Count pills** use the `pill` helper: `rounded-full`, slate-filled, low drama.
- **Admin** uses the same system at a wider `max-w-6xl`. Each page wraps itself in a
  `sheet`, its tables sit in `.sheet-table`, and its status labels use
  `badge(text, tone)`.
- **Row hover** on a list: soft fill, title underlines, row icons brighten. Divided
  rows fill full-bleed; compact rows (posts, pages) fill an inset rounded strip.
- **Dark mode** keeps the page at `slate-950` and every surface, including the nav
  and menus, at `slate-900`; the sheet gets a 1px `slate-800` ring in place of a
  shadow. Structural hairlines are `border-line`; inputs and option
  cards keep `dark:border-slate-700` for affordance.
- **Colour roles**: colours are named by the job they do, and each carries its own
  dark value. Use them in new views and when editing old ones, with no `dark:` class:

  | Role | Class | Light | Dark |
  |---|---|---|---|
  | Headings, primary labels | `text-strong` | `slate-900` | `slate-100` |
  | Supporting copy | `text-body` | `slate-600` | `slate-300` |
  | Dates, counts, hints, secondary controls | `text-muted` | `slate-500` | `slate-400` |
  | Sheets, menus | `bg-surface` | white | `slate-900` |
  | Hairlines and dividers | `border-line`, `divide-line` | `slate-200` | `slate-800` |
  | Error text | `text-danger` | `red-600` | `red-400` |
  | Buttons, small labels, bars, chart lines, large accent text | `pagecord-accent-strong` | deeper jade | the accent |
  | Text on that fill | `text-on-accent` | white | `slate-950` |
  | Selected borders, tints | `pagecord-accent` | the logo's green | light jade |

- **`slate-*` is Pagecord's own grey scale**, not Tailwind's: `application.css`
  replaces every value. Light mode is a grey with a hint of the jade, dark mode is
  cool and nearly neutral. Reach for a step only where no role fits. Don't use
  `zinc`, `stone` or `gray`.
- **Palette**: the accent is the only brand colour; never write its hex in a view.
  `red` is for danger, `amber` for warnings, `sky` for information and `emerald`
  for success. The avatar palette in `_blog_avatar` is the one place other hues
  appear.
- **Contrast**: text needs 4.5:1 against what is behind it; large text, chart
  lines and focus outlines need 3:1. Small text is never the accent, though a link may turn `pagecord-accent-strong` on hover. `slate-400`
  in light mode is for decorative icons and placeholders, never words. White on
  `pagecord-accent-strong` is a deliberate exception at 3:1. Never signal anything
  by colour alone.
- **Consistency rule**: follow the treatment already used on Posts, Comments and
  Settings before inventing a new one.
- **The Annual is a deliberate exception**: its pages and its banner have their own
  stylesheets, palette and display face (`annual.css`, `annual-banner.css`), not
  Tailwind or the accent.

## Testing

- Minitest with fixtures. Follow Rails conventions for file location.
- Focused tests for business logic – don't over-test
- Keep the suite fast. Lean on fixtures rather than creating records in the test,
  and never loop to build a pile of them to reach a threshold
- Don't test the framework or a gem. If the assertion would fail only because
  Pagy or Rails itself broke, delete it
- System tests are a last resort, for behaviour no other layer can reach. They
  are slow and prone to flaking; prefer an integration test every time
- UI review checklist: verify loading/sending/sent/error states, async redirects and background-job timing, and subscriber/count reads after async work completes. Run relevant system tests when they exist.
- **System test gotchas**:
  - Flash messages are initially hidden; use `assert page.has_content?("Text", wait: 2)` not `assert_text`
  - Never `sleep`. Wait on the observable outcome: a Capybara waiting assertion for the DOM, or a bounded early-exit poll for a database write
  - `test/test_helper.rb` sets `I18n.locale = :en` for every test, so tests needn't set it themselves

## Git Commits

- **Check the checkout first.** If `git rev-parse --abbrev-ref HEAD` is
  `gitbutler/workspace`, this is a GitButler workspace: use `but` for every write
  (`but diff` for file and hunk IDs, `but commit -b <branch> -m "..." <id>`,
  `but push <branch>`). Never `git add`, `commit`, `checkout`, `rebase` or `stash`
  here – a raw commit lands in the workspace commit and mixes every applied branch
  together. If `but` isn't available on that branch, stop and ask rather than
  falling back to git. On an ordinary checkout, plain git is fine.
- Several branches share one working tree, so other agents' edits show up in your
  diff. Commit the specific file or hunk IDs your change touched, never everything
  uncommitted, and leave other branches' changes alone.
- Work reaches `main` by `but land <branch>`, which fast-forwards `main` and
  pushes, when asked to push to `main`, land or ship. No pull request is needed;
  open one only when asked.
- Run `bin/ci` before landing. Its gem audit can turn `main` red with no
  code change, when a new advisory is published.
- Use plain branch names without category prefixes (for example `help-dialogs`, not `feature/help-dialogs` or `fix/help-dialogs`)
- Use plain PR titles without automation prefixes (for example `Help dialogs`, not `[codex] Help dialogs`)
- **NEVER** add "Co-Authored-By", "Generated with Claude Code", or any AI attribution to commit messages, PR descriptions, or code comments. This is a hard rule – no exceptions.
- Never put customer data in commit messages, PR descriptions, code comments, test names, or test data, because the repository is public: no subdomains, emails, names, user ids, or Paddle customer ids. Describe the shape of a case ("a cancellation requested weeks before it takes effect"), never the customer it came from.
- Commit to a branch and push it without asking once the change is verified: tests
  pass, or it has been checked against real data, and rubocop is clean. Landing on
  `main` still waits for an explicit instruction.
- Ask before committing changes to billing, authentication, data migrations or
  customer email, and leave design and copy uncommitted while it's still being
  iterated on.

## Tooling

- **Rubocop** auto-runs on every file edit/write via a PostToolUse hook (see `.claude/settings.json`). It runs on the host on both machines, so after a Rails bump run `bundle install` there too, or every lint fails silently
- **CI** (`bin/ci`, or the `/ci` skill): the full local pipeline, declared in `config/ci.rb`
- **What is deployed**: `/up` sends the running commit in a `Revision` header (`curl -sI https://pagecord.com/up | grep -i revision`). Compare it with `main` to see whether a deploy has gone out
- **Sentry, Support Inbox and Fizzy skills** (`/sentry`, `/support-inbox`, `/fizzy`) live in the user's `~/.claude/skills`, not the repo. Use `/fizzy` for any tracker work rather than hand-rolling the API
- **Pagecord CLI** (the `lylo/pagecord-cli` repo): its agent skill ships with the gem (`pagecord skill install`). Against the dev server, log in with `pagecord login SUBDOMAIN --base-url http://api.localhost:3000` – the `api.` host is required
- **Pagecord blog drafts**: write reviewable Obsidian posts to `Pagecord Blog Posts` in the vault: `/Users/olly/Notes/Personal` on the Mac, `/home/olly/Documents/Primary` on Linux

## Commands

Two machines are in daily use:

- **Mac** (laptop): everything runs natively on the host, Postgres included.
- **Linux** (desktop): Rails, tests and `bin/ci` run in Docker, as there is no host
  Postgres. Prefix them with `docker compose exec -T web`; without `-T`,
  non-interactive commands hang. Rubocop and brakeman also run on the host.

```bash
bin/dev                          # Start app (Rails, Tailwind, Redis, Sidekiq)
bin/ci                           # Full local pipeline
bin/rails test                   # Unit tests
bin/rails test:system            # System tests
bundle exec rubocop              # Linter
bundle exec brakeman             # Security scanner
```

## Architecture

- **Core models**: User has many Blogs (`user.blogs`, discarded ones in `all_blogs`; `User#blog` is just the first). `Blog::MAX_BLOGS_FREE` is 1, `MAX_BLOGS_PAID` 3. Blog has many Posts (posts and pages split by `is_page`), a `home_page`, NavigationItems (STI: Page, Posts, Search, Custom, Social), EmailSubscribers and SenderEmailAddresses. Post has many Upvotes, `Post::Comment`s (threaded, moderated, on the blog) and `Post::Reply`s (private replies emailed to the owner) – two separate systems
- **Auth**: Magic links via AccessRequest (1-day expiry, `purpose` login or password_reset), plus optional passwords (`PasswordSecured`). EmailChangeRequest and SenderEmailAddress use the Verifiable concern; AccessRequest has its own token handling
- **Routing**: Constraint-based – pagecord.com for app/auth, `api.` host for the API, subdomains and custom domains for blog content
- **Storage**: ActiveStorage on Cloudflare R2. Soft deletion with Discard (User, Blog, Post); `accounts:purge_cancellations` hard-deletes accounts discarded over 7 days ago once any paid period has run out; `accounts:purge_unverified` deletes accounts never verified a week after signup. `RemoveBlankBlogsJob` removes free accounts with nothing on their blog (`User.with_blank_blog`: no post or page rows, drafts and trash included, and not `Blog.reviewable`, so no bio, navigation link or footer): it emails a warning at six months (`users.blank_blog_warned_at`, set once the email has gone, 50 a run) and removes the account the day after the last day that email names, 30 days on, by discarding it with an `inactive` tombstone. It does not go through `DestroyUserJob`, so there is no billing log line. Each run first clears the warning of anyone who has since added something, and removal clears it too, so a restored account is warned afresh. `UploadQuota` (a PORO over User) is the single source of truth for what a user has uploaded – count, bytes, and what their plan still allows. `rake activestorage:users` reports it. `RemoveImageLocationJob` strips GPS (EXIF and XMP) from every JPEG, PNG and WebP once it is uploaded, losslessly via `exiftool` (needed on the server and in CI).
- **API**: `Api::BaseController` handles token auth via `Blog.find_by_api_key`, premium check, 60 req/min rate limit, `wrap_parameters false`, and RFC 5988 `Link` + `X-Total-Count` pagination headers. `Api::BadRequestError` is the 400, `Api::ForbiddenError` the 403 for subscriber-only settings. Post and page params are built by `Api::PostParams` (markdown rendering, status validation, attachment enrichment). Controllers: Posts, Pages, HomePages (singular; second create returns `422`, destroy only unsets it), Attachments (file upload → standalone blob → `attachable_sgid`), `Settings::Appearance`, `Settings::CustomCode`, and Micropub with its media endpoint. `content` is always stored as HTML; `content_format=markdown` first renders via Redcarpet with front matter support, then attachment enrichment runs on the resulting HTML. API rich text attachments are blob-only and canonicalized with the same `ActionText::Attachment.from_attachable(..., url: ...)` path used by MailParser via `Html::AttachmentPreview`. Upload limits live in `UploadLimits::CONTENT_TYPES` (`app/models/upload_limits.rb`).
- **MCP**: `Api::McpController` serves `api.<domain>/mcp` as a stateless Streamable HTTP server, hand-rolled JSON-RPC with no gem: `initialize`, `ping`, `tools/list`, `tools/call`, notifications get a 202 and GET a 405. Tools are `Mcp::Tools::*` subclasses of `Mcp::Tool` (`describe` sets description, schema and annotations; `perform(blog, **arguments)` does the work) and reuse `Api::PostParams`. Auth is the blog's API key or an `McpConnection` token from the OAuth flow (`Oauth::*` controllers: stateless signed `client_id` from dynamic registration, PKCE S256, one-shot codes, no refresh tokens). Connections are listed and revoked in Settings > API. Rack::Attack leaves a `/mcp` request with a valid token to the per-blog `rate_limit`, because Claude and ChatGPT share egress addresses; anything else stays on the per-IP throttles.
- **Caching**: `blog.updated_at` is the single invalidation boundary. Everything that changes visitor-visible state touches the blog. A scheduled post going live writes nothing, so saving one queues `Post::ReleaseJob` for its `published_at` (`Post::Schedulable`), and `Post#release` touches the blog. The job lives in Redis: after a server rebuild, re-queue every scheduled post (see the rebuild runbook). Post partials are fragment-cached on `[post, @blog.updated_at]` (`_post`, posts only, plus the excerpt flag and `accepts_comments?`; `_card_post`; `_gallery_post`), so any change to the blog re-renders every post on it, and the RSS feed has a `cache` block. Post pages use `fresh_when` ETags on `[post.id, blog.updated_at]`. Blog `after_commit :purge_cloudflare_cache` (on update, production only, debounced 5s through a `Rails.cache` lock) fires `PurgeCloudflareCacheJob` (tag-based purge by subdomain). Edge caching (`s-maxage`, `Cache-Tag`, session skip) only applies to `*.pagecord.com` – custom domains route through Caddy, not Cloudflare. Upvotes don't invalidate caches (display is handled client-side via Stimulus).
- **Background**: Sidekiq + Redis (Redis is used only by Sidekiq; Action Cable is configured for it but nothing broadcasts). `Rails.cache` is Memcached: Rack::Attack and `rate_limit` counters, the post and RSS fragment caches, and a few small lookups (Bandcamp embeds, spotlight, Tor exit nodes, CSS previews). Cron via `whenever` (see `config/schedule.rb`)
- **Custom domains**: customers CNAME or ALIAS to `proxy.pagecord.com` (or an A record to its IP). Caddy issues certificates on demand after asking `CustomDomains::VerificationsController`. Serving and certificates are gated by `custom_domain_access?` (subscribed, or within a 30-day grace after lapse), not `subscribed?`
- **External services**: Cloudflare Email Sending (transactional email) + Amazon SES (newsletters) + Postmark (inbound only), Sentry (errors), Hatchbox (hosting), Paddle (billing), OpenAI (moderation), CleanTalk (spam), Cloudflare Turnstile, Plausible, DB-IP GeoIP

### Billing & Access
- **Payments**: Paddle webhooks (`Billing::PaddleEventsController`) → Subscription model. Plans: monthly, annual, supporter, complimentary
- **Trial**: 14-day free trial. `has_premium_access?` = subscribed OR on trial. `subscribed?` = an active subscription, complimentary included; `paying?` = a paid plan only.
- Trial-eligible (`has_premium_access?`): analytics, comments, reply by email, contact form, custom Open Graph images, writing custom CSS and footers, API and Micropub
- Subscriber-only (`subscribed?`): setting a custom domain, email subscriptions, branding removal, custom head/body HTML, uncapped uploads, video uploads, custom robots.txt, up to 3 blogs. Subscribers also skip content moderation
- Free on every plan: avatar, post likes, search, colour schemes and Theme Garden designs, tags, RSS, export, 20 uploads (`UploadQuota::FREE_LIMIT`)
- **Uploads**: `UploadQuota` (PORO over User) is the single source of truth – count, bytes, and what the plan allows. Enforced by `UploadQuota::Validator` on Post; the direct-upload endpoint check is an advisory pre-check only. A save that crosses the limit is allowed; the next upload is refused. Only blobs a save *introduces* are checked, so a lapsed subscriber can still edit old posts
- **Lapsing**: content and appearance you made keeps rendering (custom CSS, footer, robots.txt, uploads); custom head/body HTML stops. Ongoing services stop (newsletter, the analytics dashboard, API; page views are still recorded), and so do `Blog#accepts_replies?` and `#accepts_subscribers?`. Custom domains keep working for the 30-day grace, then `Blogs::ClearLapsedCustomDomainsJob` clears them. `Blog#branding_visible?` brings our branding back
- Payment failures handled automatically by Paddle Retain – don't email customers about failed payments
- **Invoices**: customers view past invoices via Paddle's customer portal. `App::Settings::Subscriptions::PaddleInvoicesController#show` mints a portal session (`POST customers/:id/portal-sessions`) and redirects – don't build an inline invoice list

### Content Pipeline
- **Email-to-blog**: ActionMailbox → PostsMailbox → MailParser (HTML pipeline: body extraction → monospace detection → image unfurl → inline attachments → tag extraction → sanitize; plain text: to HTML → tags → image unfurl). `digest-reply-*` addresses go to DigestReplyMailbox instead
- **Content moderation**: OpenAI API via `ContentModerator`. `ContentModerationBatchJob` runs hourly, queuing up to 100 posts changed in the last 24h. Flagged posts stay visible for admin review. Daily digest to admin via `ContentModerationDigestJob`.
- **Spam detection**: comments, email replies and contact form messages (`SpamCheckable`) go through `MessageSpamDetector`, backed by CleanTalk. Every signup is screened in the background (`ScreenUserJob`, which retries CleanTalk timeouts, → `User::Screenable#screen`, CleanTalk `check_newuser`) and the checks it failed kept in `User::Screening`. Nothing is blocked yet: the moderation queue labels failed screenings, and the Screening tab (`User::Screening::Accuracy`) compares them with manual review as false positives and missed spam. Request-level guards (honeypot, Tor, timing, Turnstile, suspicious emails) stay in `SpamPrevention`.
- **Dynamic variables**: `DynamicVariableProcessor::TAGS` is the list (`posts`, `posts_by_year`, `tags`, `email_subscription`, `contact_form`, `search`, `table_of_contents`, `updated_at`…). Processed in pages only (`is_page: true`); code blocks are left alone
- **Excerpt break**: `{{ more }}` or `<!--more-->` marker splits a post into a teaser and the rest. `ExcerptBreak` parses the marker; `Post#excerpt_html` exposes the teaser (computed on demand, memoized – no DB column). Stream layout renders teaser + "Read more" link; cards use `card_excerpt_html` (`Html::CardExcerpt`): the full teaser as plain paragraphs, or the post cut at 324 characters. Full post views, RSS, and digest emails render full content with the marker stripped. Help doc: `docs/help-guide/excerpt-breaks.md`.
- **OG images**: chosen at render time by `OpenGraphHelper#open_graph_image`: the worker image if `open_graph_image_suppressed?`, else an uploaded `post.open_graph_image`, else the first image, else a signed URL to the external OG worker

### Analytics
- PageView (raw, recent) + `Rollup` (from the `rollups` gem, historical). `RollupAndCleanupPageViewsJob` runs monthly, rolling up and deleting views older than the previous month.
- `app/models/analytics/`: `Base` (cutoff_time), `Summary`, `Chart`, `Referrers`, `Trending`, `Leaderboard`, `Countries`; `AdminReport` backs the site-wide admin dashboard; `DemoData` is the sample data non-premium users see
- Privacy: visitor_hash (SHA256 of IP+UA+date), no raw IPs
- Own visits: visiting a blog with `#pagecord-ignore-my-visits` makes `pv_controller` save a localStorage flag on the blog's domain and stop sending page views from that browser; `#pagecord-count-my-visits` clears it. The Analytics page links there, in a notice the owner can dismiss
- Referrer tracking with domain normalization, search/social classification via `Referrer` model

### The Annual
- `Blog::Annual` is a blog's year in review, one `blog_annuals` row per blog and year with its numbers in `stats`. `bin/rails annuals:compile YEAR=2026` queues `Blogs::CompileAnnualJob` for every blog with enough posts, and `qualifies?` decides in the owner's timezone: 5 posts across 3 months. Recompiling overwrites the stats and removes an annual that no longer qualifies
- It stores only what the pages show. Reads, comments and subscriber counts are never kept: an annual is private until its owner shares it, and those numbers are often small. Most-read posts are kept as ids and rendered live, so a post hidden since stays off the share card. Whether there is a pictures page is decided at compile: no subscription, no `pictures` count
- `/app/annual/:year` (`App::AnnualsController`, layout `annual`) is the story pages, and stays reachable after the banner is dismissed. Blogs without a subscription get no pictures page. The share card is saved as a PNG that `annual_controller.js` draws on a canvas from the browser's own layout; nothing is rendered or stored on the server
- The banner (`_annual_banner`) shows until Twelfth Night, 5 January, unless dismissed; a cookie remembers the dismissal for a year on that browser. Its stylesheet, and so the display face, loads only when it shows. Settings links to the latest annual. All of it sits behind the `annual` feature, on per user or for everyone with `FEATURE_ANNUAL=true`

### Email Features
- **Mailers**: transactional mail inherits `CloudflareMailer`; newsletter mail (digests, digest replies, subscription confirmations) inherits `NewsletterMailer`, which sends through Amazon SES. SES drops sends to addresses on its suppression list without an error; the admin Deliverability page (`DeliverabilityReport`) lists those subscribers and the account's health
- **Post digests**: Emails to confirmed EmailSubscribers. Two delivery modes (`email_delivery_mode` enum in `EmailSubscribable`):
  - **Digest** (default): cron runs `post_digests:deliver` hourly on Tuesdays; `PostDigestScheduler` queues `GeneratePostDigestJob` for blogs where it is 8am in the owner's timezone. `PostDigest.generate_weekly_digest_for` finds new posts since last digest.
  - **Individual**: User manually sends single posts from the post editor via `App::Posts::BroadcastsController`. `PostDigest.generate_individual_for` creates a one-post digest. `Post::Emailable` concern provides `individually_sendable?`/`send_to_subscribers!`. A post can be sent within 14 days of publishing (`SEND_WINDOW`), and a user is capped at 5,000 individual-send emails a month by `User::NewsletterSending`; weekly digests are not counted.
  - Both modes reuse the same infrastructure: `PostDigest` (with `kind` enum: `weekly_digest`/`individual`) → `PostDigest::DeliveryJob` (`newsletters` queue) → `PostDigest::SesDelivery`, paced to the account's send rate. It is production only; other environments send through `PostDigestMailer`. Posts sent individually are excluded from future weekly digests via `DigestPost` join records.
  - Requires `email_subscriptions_enabled` + `subscribed?`. Custom sender addresses via `SenderEmailAddress` (max 3 per blog, requires verification).
- **Reply by email**: a `Post::Reply` from the blog's form goes through `SendPostReplyJob` (spam check) to `ReplyMailer`. Replies to digest emails are forwarded by `DigestReplyMailer`, from confirmed subscribers only.
- **Blog export**: HTML or Markdown ZIP via `BlogExportJob`. Auto-cleanup after 7 days. Rate limited to 5/day.

### Syndication
Pagecord follows the IndieWeb's POSSE: publish on your own site, syndicate elsewhere. The code uses the IndieWeb and Micropub terms; the copy customers read says "share".

- **Terms**: the Pagecord post is the *original*; a *syndication* (`Post::Syndication`) sends one *syndicated copy* of it to one *syndication target* (`Blog::SyndicationTarget`, Micropub's term for a destination), and `url` is the copy's address, the IndieWeb's u-syndication link. A target is anything that receives a copy of the post – a Bluesky or Mastodon account today, a chat channel or an archive conceivably – so it is not named "social" or "account". Something that only announces a post (a search engine ping, a Webmention) is not a target. *Backfeed*, replies and likes on the copies flowing back, is the IndieWeb name to keep for that if it is ever built. Mastodon and Bluesky are not "silos": the IndieWeb uses that for centralised sites that don't federate
- **Targets** are single-table inheritance on `service` (`bluesky`; `SERVICES` lists them, and `sti_name` stores the short name). Each service's subclass connects (its own validations) and implements `publish(syndication)`, returning the copy's URL or raising `Blog::SyndicationTarget::Unauthorized` or `Error` with a message fit for the customer. `Blog::SyndicationTarget::Bluesky` takes a handle and an app password, checked with Bluesky when saved, and records the account's DID in `uid` so a changed handle keeps working; only accounts on Bluesky's own servers are supported. The secret is stored with Active Record encryption, whose keys are derived from `secret_key_base` (`config/initializers/active_record_encryption.rb`): rotating it, or rolling back past that initializer, makes stored secrets unreadable
- `Post::Syndicatable`: a post going live creates a syndication per target set to Automatic and queues `Post::Syndication::DeliverJob` five minutes later (`SYNDICATION_DELAY`). A post goes live whenever a save takes it from not live to live (published, moved from the future to now, unhidden), or when a scheduled post is released. `syndicatable?` is the one rule for what may go out: a live, visible post on a blog that `syndicates?` (kept, not password protected, subscribed, feature on). Posts dated more than a day back (`SYNDICATION_WINDOW`) are never syndicated automatically. At most three a minute go to a target automatically (`BURST_LIMIT`, counting those sent or waiting); a post beyond that gets a failed syndication saying why, so an import can't flood an account and nothing is skipped silently. The count takes in posts shared by hand, and it is a rate: a long import still sends three a minute. `syndicate_now`, from the Share, Share now and Try again buttons in the editor band, queues it to go at once (`expedite`), for 14 days after publishing (`OFFER_WINDOW`); the band's `frame-refresh` controller reloads it every two seconds from `App::Posts::SyndicationsController#show`, which renders the band alone, until it lands. It polls because Action Cable isn't mounted (`config.action_cable.mount_path = nil`)
- A syndication is pending, delivered, failed (`error`) or cancelled (`cancelled_at`), one per post and service. A pending one more than ten minutes past its `due_at` is `stalled?`, which the band and the list treat as failed, so a lost job is never left saying "Sharing". A failed or cancelled syndication is never sent by itself again, only by `syndicate_now`; switching a target to Manual cancels its pending ones; Dismiss on a failed one cancels it. The band and the list pills show only while the blog `syndicates?` and the target is connected, and a failure stops being marked after `OFFER_WINDOW`. A pending syndication whose post is no longer syndicatable when its job runs is deleted, so the post can go when it next goes live. Restoring a post from the trash is not going live: it is offered Share, not sent. Disconnecting a target keeps its delivered syndications (`target_id` nulled) and deletes the rest. `deliver` never raises: anything unexpected is reported to Sentry and fails the syndication, recorded after the lock's transaction has ended so a database error inside it can't stop that
- **Bluesky**: `Bluesky::Copy` decides what goes out, when it is sent, not when it is queued. An untitled post that fits Bluesky's 300 characters and holds nothing but up to four photos goes whole: paragraphs, links, the photos with their alt text, and no link back; if it is only photos, their captions are the text. Anything else is the title, or the text cut at a word with "…", with a link card whose picture is the post's Open Graph upload or first image. The post's tags go as Bluesky's hidden tags (eight at most, none over 64 characters), and its language goes too. `Bluesky` is the API client and the only thing that talks to Bluesky; it fetches nothing from an address a customer controls. Each syndication posts under a record key derived from it (`Bluesky.record_key`), and `post` first asks whether that key exists, so a retry after a lost response can't post twice. Copy links use the account's DID. What Bluesky says goes to the log; the customer sees one of a few plain messages. A refused app password sets the target's `unauthorized_at`, which Settings shows until a syndication succeeds or the account is reconnected
- Tests can't reach Bluesky: `test_helper` makes `session`, `posted?` and `request` raise, and `BlueskyStubs` (`test/support/concerns`) stands in for a connected account
- All of it sits behind the `syndication` feature, on per user or for everyone with `FEATURE_SYNDICATION=true`

### Lifecycle Emails
- **Welcome**: `WelcomeMailer.welcome_email` after email verification
- **Marketing emails**: `users.marketing_consent` (the signup checkbox) is consent to `MarketingMailer`'s emails, which send only with it and add a one-click unsubscribe (`MarketingEmails::UnsubscribesController`, token from `generates_token_for :marketing_email_unsubscribe`). Settings > My Account turns it on and off. The newsletter is separate: the same checkbox subscribes a verified user to blog.pagecord.com (`MarketingAutomation::AddContactJob`), and from then on it is an ordinary blog subscription with its own unsubscribe link.
- **Writing nudge**: hourly `SendMarketingEmailsJob` emails free users one `writing_nudge`, ever (`User::MarketingEmail`), at 9am their time: 3 to 7 days after signup with nothing published, or when their only post is 3 to 7 days old and the account is under a month old. Its subject and opening change with whether they have posted.
- **Trial**: daily `SendTrialReminderEmailsJob` (3 days before the end) and `SendTrialEndedEmailsJob`, both via `FreeTrialMailer`
- **Empty blog warning**: `BlankBlogMailer.removal_warning`, sent by `RemoveBlankBlogsJob`. Transactional: it ignores `marketing_consent` and has no unsubscribe
- **Renewal reminders**: `Subscription::SendRenewalRemindersJob` emails annual and supporter plans 2 weeks before `next_billed_at`, at most once a year
- **Cancellation**: `SendCancellationEmailJob` sends appropriate email (subscriber vs free account). `DestroyUserJob` soft-deletes, records an `AccountTombstone` and cancels Paddle; the hard delete comes later (see Storage).

### Feature Toggles
- Feature flags are stored on `users.features` as an array column. `annual` and `syndication` are defined.
- Define one in `config/features.rb` using the `feature_toggles` gem: `feature :name do |user: nil, blog: nil| ... end`
- `ApplicationController#current_features` returns `Rails.features.for(user: Current.user, blog: @blog)` and is exposed to controllers/views. In app code prefer `current_features.enabled?(:feature_name)`; in models check `user.features.include?("feature_name")`.
- Feature-gated app UI should also guard direct routes with a `before_action` and redirect when disabled.

### Key Concerns
- **Subscribable**: Trial management (14 days), `has_premium_access?`, `subscribed?`, `paying?`, `custom_domain_access?`
- **Themeable**: 7 preset themes + custom, fonts, page widths, hex color validation
- **Blog::Design**: a Theme Garden design is a `ThemeTemplate` row (metadata only) plus a stylesheet in `app/assets/stylesheets/themes/<slug>.css`, linked on the blog page before the blog's own `custom_css` via `theme_template_id` + `theme_template_version`. No template is Classic. Small fixes (no intended visual change) edit the file in place; a redesign is `<slug>-2.css` with `version` bumped, and blogs keep the version they applied until `theme_templates:usage` (discarded blogs included) shows a file unused. There's no admin: a new design, a version bump or a reorder is a data migration plus the file, and a slug never changes once saved. `blogs.css` takes structural changes only, never look changes. `bin/rails theme_templates:snapshots` compares every design's computed CSS with its recorded snapshot (it isn't in the test suite); run it after any change to `blogs.css` or the blog markup, which must leave every design's snapshot untouched (re-record only Classic, with `theme_templates:snapshots:record`), and each design file states the header layout it relies on
- **Blog::Reviewable**: the manual spam review. `reviewed_at` gates search indexing (`search_indexable?`, which a subscription also grants) and the Spotlight. A subscriber's blog is reviewed at creation. `Blog.awaiting_review` is the one definition behind the moderation queue, its badges and `BlogReviewDigestJob`: unreviewed and `reviewable`, meaning it has a published post, bio text, a navigation link or a custom footer. A blank blog is never queued and can't be reviewed, so it stays unindexed until it publishes and is then looked at; `Blog.awaiting_content` lists those on the moderation Blank blogs tab, which has no count so it can't nag. Spam and Remove, in the queue and on the account page, go through `Admin::UsersController#destroy`: they discard the user and leave `reviewed_at` alone, so a restored account that was never reviewed returns to the queue
- **Sluggable**: URL slug generation with reserved words
- **Taggable**: Tag management with validation, normalization, querying
- **Verifiable**: Token-based verification with 24h expiry (EmailChangeRequest, SenderEmailAddress)
- **CssSanitizable**: Custom CSS validation (32KB limit, `Css::Sanitizer::MAX_CSS_SIZE`)

### Media Embeds

Client-side system that replaces bare links (URL = link text, alone on its line) with rich embeds, in `.post-body` on blog pages and in the editor.

- **Registry**: `app/javascript/embeds/media_sites.js` lists every site in match order – first match wins, so broad patterns go last. A new site needs a module there and a `preload: false` pin in both `config/importmap.rb` and `config/importmap.blog.rb`. Posts store the bare link, never the iframe.
- **Editor**: `app/javascript/editor/embed_node.js` renders the same embeds via `editorMediaSites()`; Strava and plain images are excluded (`NOT_IN_EDITOR`).
- **Base class**: `app/javascript/embeds/media_site.js` takes `(regex, getEmbedUrl, createEmbedIframe)`.
- **Sites**: YouTube (incl. YouTube Music, playlists), Spotify, SoundCloud (asks `soundcloud.com/oembed` whether the link has a player), Apple Music and Podcasts, Tidal, Bandcamp, Transistor (`share.transistor.fm`), Strava (injects strava-embeds.com's script), GitHub Gists (`srcdoc`), Bluesky (resolves handles via `public.api.bsky.app`, resizes via `postMessage`), direct image URLs.
- **Bandcamp**: its embed URL is only in the page's `og:video` tag, which CORS hides from the browser, so `bandcamp.js` GETs `Api::Embeds::BandcampController#show`, which fetches it server-side, caches it 7 days and returns it. It is served on every domain, unauthenticated, and is not part of the token API. If the tag is missing, the embed is skipped.
- **CSP**: blog pages (`BlogContentSecurityPolicy`) and the editor (`EditorContentSecurityPolicy`) allow any `https` frame, so a new embed domain needs no CSP change. `config/initializers/content_security_policy.rb` is the app's report-only policy.

## Key Gotchas

- **ActionText before_save**: Read from `content.to_s` directly – ActionText changes aren't persisted until callback completes
- **Rich text saves render the body**: `ActiveStorage::Attachment`'s auto-generated presence validator on `:record` calls `RichText#blank?`, which renders the whole body once per embedded attachment. Rails resolves the attachments in one query, but the renders still add up (an 80-photo post took 415ms to save instead of 166ms). `config/initializers/active_storage.rb` swaps the validator for a nil check; a test in `test/models/post_test.rb` guards it. Never add an `EachValidator` to an attribute that returns a `RichText` – `value.blank?` renders.
- **Attachment lookups**: Action Text loads a body's attachables in one query per model while it renders or lists its attachments, and ignores preloaded embeds, so `for_blog_render` preloads none. A query test in `test/models/post_test.rb` guards it.
- **API Markdown attachments**: Redcarpet wraps standalone raw `<action-text-attachment>` tags in `<p>` tags. `Api::PostParams` must unwrap attachment-only paragraphs after Markdown conversion or rendered blog HTML loses the outer `<action-text-attachment>` wrapper.
- **Blog views**: No Tailwind. Blog styles are `blogs.css`, `blog-themes.css` and the `lexxy-*.css` files in `app/assets/stylesheets/`
- **Post text_summary**: Cached plain text column updated via before_save. Use `display_title`, `summary(limit:)` – don't parse ActionText in loops
- **Analytics**: Uses mixed data (raw PageViews for recent, Rollups for historical). `cutoff_time` returns 1900-01-01 when no rollups exist to ensure raw data is always used.
- **Client IP**: Use `request.ip` / `req.ip`. The `cloudflare-rails` gem (production only) patches Rack/Rails proxy checks so X-Forwarded-For is walked correctly past Cloudflare's edges. Never parse `HTTP_X_FORWARDED_FOR` yourself – the leftmost value is attacker-controlled and bypasses Rails' trusted-proxy filtering. Rack 3 also honours RFC 7239 `Forwarded` ahead of X-Forwarded-* by default; we pin `Rack::Request.forwarded_priority = [:x_forwarded]` in `config/initializers/rack_request.rb` to neutralise that. (See incident 2026-05-01.)
