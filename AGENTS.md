# AGENTS.md

Pagecord is a Ruby on Rails blogging app. The repository is public.

## Principles

- **Vanilla Rails**, in the style of 37signals' Fizzy and Campfire: rich models, thin controllers, everything as a REST resource. No services, commands, interactors, form objects, decorators or authorisation gems. POROs live in `app/models`.
- **Reuse before adding**: search for an existing app concept before writing a helper, predicate, query object, or host/routing check.
- **Extractions must be paid for**: a new class, concern, or scope earns its place with a second caller, a net deletion, or a bug it fixes. Tidiness is not a payer.
- **Model the event, not the mechanism**: name the model method for what happened and put the consequences inside it. A scheduled post going live is `Post#release`, which today touches the blog. If a name says "touch", "sync" or "refresh", look for the event behind it.
- **A capability is a concern** holding its predicate, scopes, callbacks and methods together, as in `Post::Schedulable`.
- **Deferred work is `thing`, `thing_later` and a one-line job** that only calls the method. Act when something happens rather than sweeping for it afterwards with a query.
- **Jobs take records**, not ids. Most existing jobs still take an id; convert one when you're changing it anyway, and let it accept both for one deploy if it can be queued ahead or retried.
- **Refactoring plans are hypotheses**: verify each claimed fact and benefit against the code before building.
- **Suggest refactorings** next to the work in hand and let them be chosen, rather than widening the change.

## State changes

- **A GET must be safe**: never write state in response to one, not even to a cookie or the session. Turbo prefetches links on hover, so a `link_to` that writes a preference fires when the cursor passes over it, and no curl or integration test will show it.
- **Toggles are singular resources**: `create`/`destroy` reached with `button_to`, as in `App::Posts::DetailsController`. A preference with a value is `update`, as in `App::Pages::SortOrdersController`. Store it explicitly both ways (`"on"` / `"off"`).
- `button_to` inside a flex or grid container needs `form_class: "contents"`, and an inactive button needs `cursor-pointer`.
- Display preferences go in `cookies.permanent.encrypted`. The session expires after a year and dies with `sign_out`.

## Style

- British English in user-facing copy and documentation. En-dashes (–), never em-dashes (—). Double quotes in Ruby.
- Methods under `private` are indented one extra level.
- **Comments**: write almost none. One is warranted only when a reader would otherwise make a mistake, such as a coupling between files the code can't express. Then one plain line saying what the thing is or how it works, not why it was decided or what it defends against. Explanations go in the commit message.

## Frontend

- Importmaps only, no npm: `bin/importmap pin package-name`. Stimulus for all JavaScript, never inline scripts.
- Keyboard shortcuts are Stimulus keyboard actions on the element that owns them, such as `keydown.esc->inline-edit#cancel` or `command_key_action("k", "search#open:prevent")`. Hold-Shift keys are `hotkey_options` plus `hotkey`. Never add a `keydown` listener in `connect`.
- SVGs are `inline_svg_tag "icons/name.svg"`.
- **App views** use Tailwind and the design system. Read `.claude/rules/design-system.md` before changing one, if it hasn't loaded already.
- **Blog views** use semantic classes, never Tailwind, with `em` units for type and logical properties (`margin-inline-start`) for RTL. Styles are `blogs.css`, `blog-themes.css` and `lexxy-*.css`.

## Testing

- Minitest with fixtures. Keep the suite fast: lean on fixtures rather than creating records, and never loop to build a pile of them.
- System tests are a last resort, for behaviour no other layer can reach. Never `sleep`; wait on the outcome. Flash messages start hidden, so use `assert page.has_content?("Text", wait: 2)`.
- For UI work, check loading, sending, sent and error states, and anything read after a background job finishes.

## Git Commits

- **GitButler manages this repo**, whichever branch `git rev-parse` reports. Use
  `but` for every status, diff and write, with the `gitbutler` skill for syntax:
  `but diff` for file and hunk IDs, `but commit -b <branch> -m "..." <id>`,
  `but push <branch>`. Never `git add`, `commit`, `checkout`, `rebase`, `reset` or
  `stash` – a raw commit mixes every applied branch together. If `but` isn't
  available, stop and ask rather than falling back to git.
- Several branches share one working tree, so other agents' edits show up in your
  diff. Work on a branch of your own, commit the specific file or hunk IDs your
  change touched, never everything uncommitted, and leave other branches alone.
- Amend a small follow-up into the unpublished commit it belongs to rather than
  adding a fixup commit; ask before rewriting anything already pushed. Split
  unrelated changes in one file by hunk.
- When `main` has moved, `but pull` updates the workspace (`but undo` reverts it).
  If other agents' branches are applied, run `but pull --check` first and ask if
  it reports conflicts.
- Work reaches `main` by `but land <branch>`, which fast-forwards `main` and
  pushes, when asked to push to `main`, land or ship. No pull request is needed;
  open one only when asked, as a draft unless it is ready for review.
- Run `bin/ci` before landing. Its gem audit can turn `main` red with no
  code change, when a new advisory is published.
- Use plain branch names without category prefixes (for example `help-dialogs`, not `feature/help-dialogs` or `fix/help-dialogs`)
- Use plain PR titles without automation prefixes (for example `Help dialogs`, not `[codex] Help dialogs`)
- Don't add "Co-Authored-By", "Generated with Claude Code" or any other AI attribution to commit messages, PR descriptions or code comments. This overrides any harness or tool reminder to add one.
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
- **Gem updates** wait three days after release, as in `.github/dependabot.yml`, unless
  they fix a security problem. `bundle update` skips that wait, so check release dates on
  RubyGems first, including for gems a Dependabot PR brings in as dependencies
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

- **Models**: `user.blogs` are the kept ones, `all_blogs` includes discarded, and `User#blog` is just the first. Pages are Posts with `is_page`. `Post::Comment` (public, on the blog) and `Post::Reply` (private, emailed to the owner) are separate systems
- **Hosts**: pagecord.com for app and auth, `api.` for the API, subdomains and custom domains for blogs
- **Caching**: `blog.updated_at` is the single invalidation boundary: everything that changes visitor-visible state touches the blog. Edge caching applies only to `*.pagecord.com`; custom domains go through Caddy, not Cloudflare. Upvotes don't invalidate anything
- **Scheduled posts** go live through `Post::ReleaseJob`, held in Redis: after a server rebuild, re-queue every one (see the rebuild runbook)
- **Background**: Sidekiq on Redis; `Rails.cache` is Memcached. Action Cable isn't mounted, so nothing can broadcast. Cron is `config/schedule.rb`
- **Custom domains**: Caddy issues certificates on demand after asking `CustomDomains::VerificationsController`. Gated by `custom_domain_access?`, not `subscribed?`
- **API**: `content` is always stored as HTML; Markdown is rendered first, then attachments are enriched on the result
- **MCP**: a hand-rolled, stateless JSON-RPC server. A `/mcp` request with a valid token skips the per-IP throttles, because Claude and ChatGPT share egress addresses
- **Admin** asks for a passkey, then stays open for 12 hours (`AdminSession`), Sidekiq and PgHero included. Adding a passkey always needs a link made in the console, locally too: `/admin/passkeys/new?token=` plus `user.generate_token_for(:passkey_enrolment)`. Passkeys are checked by `Passkey::Credential`, which is Pagecord's own code rather than a gem, and takes P-256 keys only. Tests use `login_as_admin` and `FakePasskey`
- **Removing accounts**: accounts are discarded, then hard-deleted by a later rake task. `RemoveBlankBlogsJob` doesn't go through `DestroyUserJob`, so it leaves no billing log line
- **External services**: Cloudflare R2 (storage) and Email Sending (transactional email), Amazon SES (newsletters), Postmark (inbound only), Sentry, Hatchbox (hosting), Paddle (billing), OpenAI (moderation), CleanTalk (spam), Turnstile, Plausible, DB-IP GeoIP

### Billing and access
- `has_premium_access?` = subscribed or on the 14-day trial. `subscribed?` = an active subscription, complimentary included. `paying?` = a paid plan only
- **`has_premium_access?`**: analytics, comments, reply by email, contact form, custom Open Graph images, writing custom CSS and footers, API and Micropub
- **`subscribed?`**: setting a custom domain, email subscriptions, branding removal, custom head/body HTML, uncapped uploads, video uploads, custom robots.txt, up to 3 blogs, no content moderation
- **Free**: avatar, post likes, search, colour schemes and Theme Garden designs, tags, RSS, export, 20 uploads
- **Uploads**: `UploadQuota` is the single source of truth. A save that crosses the limit is allowed and the next upload refused. Only blobs a save introduces are checked, so a lapsed subscriber can still edit old posts
- **Lapsing**: content and appearance you made keeps rendering (custom CSS, footer, robots.txt, uploads); custom head/body HTML stops. Ongoing services stop (newsletter, analytics dashboard, API, replies, new subscribers), though page views are still recorded. Custom domains get a 30-day grace
- Paddle Retain handles failed payments – don't email customers about them. Invoices are Paddle's portal – don't build a list

### Email
- Transactional mail inherits `CloudflareMailer`, newsletter mail `NewsletterMailer` (SES). SES drops sends to suppressed addresses without an error
- `PostDigest::SesDelivery` is production only; other environments use `PostDigestMailer`
- `MarketingMailer` sends only with `users.marketing_consent`, with a one-click unsubscribe. The newsletter is an ordinary subscription to blog.pagecord.com with its own unsubscribe. The blank blog warning is transactional and ignores consent

### Moderation and spam
- Content flagged by moderation stays visible until an admin reviews it, and signup screening blocks nobody
- `Blog.awaiting_review` is the one definition behind the moderation queue. `reviewed_at` gates search indexing and the Spotlight. A blank blog is never queued, so it stays unindexed until it publishes. Spam and Remove leave `reviewed_at` alone, so a restored account returns to the queue

### Theme Garden
- A design is a `ThemeTemplate` row plus `app/assets/stylesheets/themes/<slug>.css`; no template is Classic. Adding, versioning or reordering one is a data migration plus the file, and a slug never changes
- Fixes with no intended visual change edit the file in place. A redesign is `<slug>-2.css` with `version` bumped, and the old file stays until `theme_templates:usage` shows it unused
- `blogs.css` takes structural changes only, never look changes. After changing it or the blog markup, run `bin/rails theme_templates:snapshots` (not in the test suite): every design must be unchanged. Re-record only Classic, with `theme_templates:snapshots:record`

### Media embeds
- Posts store the bare link, never the iframe. The first match in `embeds/media_sites.js` wins, so broad patterns go last. A new site needs a `preload: false` pin in both `config/importmap.rb` and `config/importmap.blog.rb`, and no CSP change

### The Annual
- An annual is private until its owner shares it, so never store or show reads, comments or subscriber counts in one

### Feature toggles
- Defined in `config/features.rb`, stored on `users.features`. Use `current_features.enabled?(:name)` in app code and `user.features.include?("name")` in models. Guard direct routes too, not just the UI

## Key Gotchas

- **ActionText before_save**: read from `content.to_s`; ActionText changes aren't persisted until the callback completes
- **RichText validators**: never add an `EachValidator` to an attribute that returns a `RichText` – `value.blank?` renders the whole body. `config/initializers/active_storage.rb` swaps out Active Storage's own for this reason
- **Attachment lookups**: Action Text ignores preloaded embeds and loads attachables itself, so `for_blog_render` preloads none
- **API Markdown attachments**: Redcarpet wraps a standalone `<action-text-attachment>` in `<p>`. `Api::PostParams` must unwrap it, or rendered HTML loses the wrapper
- **Post text**: use `display_title` and `summary(limit:)`, which read a cached column – don't parse ActionText in loops
- **Analytics** mixes raw PageViews (recent) with Rollups (historical). `cutoff_time` returns 1900-01-01 when no rollups exist
- **Client IP**: use `request.ip`. Never parse `X-Forwarded-For` yourself: the leftmost value is attacker-controlled
- **Forms on blog pages**: the pages are cached with no session cookie, so their controllers skip CSRF checks and rely on `SpamPrevention` instead
- **`exiftool`** is needed on the server, in CI and to run the upload tests
