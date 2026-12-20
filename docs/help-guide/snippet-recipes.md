---
title: "Snippet recipes"
published: true
published_at: 2026-12-20T17:00:00+00:00
---

These are snippets you can paste into **Settings** → **Custom Code** → **New snippet**, change to suit, and place on any page. Each one is self-contained, so take only the ones you want.

Read [Snippets](custom-code.md#snippets) first if you haven't made one before. They work on pages, including a custom home page, but not in posts. For something that runs on every page or every post, see [Custom code recipes](custom-code-recipes.md).

If you build a good one, [please let me know](https://help.pagecord.com/support) and I'll consider adding it to this page.

> Note: Snippets are an advanced feature and need a subscription. Customer support for writing or debugging custom code is not possible.

<div>
{{ table_of_contents | heading: "Table of Contents" }}
</div>

---

## A map, form or booking calendar

This is the most useful snippet of all, and there's hardly any code in it. If a service gives you an **embed code**, you can paste it into a snippet and put it on a page. That covers Google Maps, Google Forms, Tally, Typeform, Calendly, Cal.com, ticket sellers and plenty more. Look for **Share** or **Embed** in the service, and copy the HTML it gives you.

If the code is an `<iframe>`, it often comes with a fixed width that's too wide for a phone. Delete the `width` and `height`, and add a `style` like the one here:

```html
<iframe src="https://www.openstreetmap.org/export/embed.html?bbox=-3.2100%2C55.9430%2C-3.1800%2C55.9570&layer=mapnik"
  title="Map of Edinburgh" loading="lazy"
  style="display: block; width: 100%; height: 24rem; border: 0; border-radius: 0.5rem;"></iframe>
```

Change the `title` to say what it is, because that's what a screen reader announces.

You don't need a snippet for YouTube, Spotify, Bandcamp and the other sites Pagecord already knows about. Put the link on a line of its own and it becomes a player. See [Media embeds](media-embeds.md).

## A button

For the one thing you'd like people to do: book a call, buy the book, leave a tip. It uses your theme's button colours. Change the link and the words of course:

```html
<p><a class="big-button" href="https://buymeacoffee.com/heyolly">Buy Olly a coffee</a></p>

<style>
  .big-button.big-button { display: inline-block; padding: 0.75em 1.5em; border-radius: 99px; background: var(--color-button-bg); color: var(--color-button-text); text-decoration: none; }
  .big-button.big-button:hover { background: var(--color-button-hover); color: var(--color-button-text); }
</style>
```

## Questions that open and close

A list of questions, each opening to show its answer. It suits an FAQ, a services page or a long list of notes. There's no JavaScript. Copy a `<details>` block for each question:

```html
<div class="questions">
  <details>
    <summary>Do you ship overseas?</summary>
    <p>Yes, to most countries. It takes about two weeks.</p>
  </details>
  <details>
    <summary>Can I return a print?</summary>
    <p>Of course. Send it back within 30 days and I'll refund you.</p>
  </details>
</div>

<style>
  .questions { margin-block: 1.5rem; border-top: 1px solid var(--color-border); }
  .questions.questions details { margin: 0; padding: 0; border-bottom: 1px solid var(--color-border); }
  .questions.questions summary { margin: 0; padding-block: 0.9rem; font-weight: 600; cursor: pointer; }
  .questions.questions p { margin: 0 0 1rem; }
</style>
```

The text lives in the snippet rather than the page, so your blog's own search won't find it.

## A photo carousel

Turns a photo gallery into a carousel you can swipe, with arrows, dots and a counter. Photos are shown whole, never cropped.

Add a gallery to your page as usual, then put the snippet on a line below it. It uses the nearest gallery above it, so a page can have several carousels: add the same snippet under each gallery. Tapping a photo still opens it full size.

```html
<!-- Put this below a photo gallery. It uses the nearest one above it -->
<style>
  .photo-carousel { position: relative; margin-block: 1.5rem; }
  .photo-carousel .attachment-gallery.attachment-gallery { display: flex; gap: 0; margin: 0; overflow-x: auto; scroll-snap-type: x mandatory; scrollbar-width: none; border-radius: 0.5rem; background: var(--color-bg-subtle); }
  .photo-carousel .attachment-gallery::-webkit-scrollbar { display: none; }
  .photo-carousel .attachment-gallery > * { flex: 0 0 100%; margin: 0; scroll-snap-align: center; scroll-snap-stop: always; }
  .photo-carousel .attachment-gallery img { display: block; width: 100%; height: auto; max-height: none; aspect-ratio: var(--frame, 4 / 5); object-fit: contain; border-radius: 0; margin: 0; }
  .photo-carousel button { position: absolute; top: 50%; translate: 0 -50%; display: grid; place-items: center; width: 2.25rem; height: 2.25rem; padding: 0; border: 0; border-radius: 50%; background: rgb(255 255 255 / 0.85); color: #111; box-shadow: 0 1px 4px rgb(0 0 0 / 0.3); cursor: pointer; }
  .photo-carousel button::before { content: ""; width: 0.55rem; height: 0.55rem; border: solid; border-width: 2px 2px 0 0; rotate: 45deg; translate: -0.1rem; }
  .photo-carousel .previous::before { rotate: -135deg; translate: 0.1rem; }
  .photo-carousel button:disabled { visibility: hidden; }
  .photo-carousel .previous { inset-inline-start: 0.75rem; }
  .photo-carousel .next { inset-inline-end: 0.75rem; }
  .photo-carousel .count { position: absolute; top: 0.75rem; inset-inline-end: 0.75rem; padding: 0.2rem 0.6rem; border-radius: 99px; background: rgb(0 0 0 / 0.6); color: #fff; font: 0.8rem/1.5 system-ui; }
  .photo-carousel .dots { display: flex; justify-content: center; gap: 0.35rem; margin-top: 0.75rem; }
  .photo-carousel .dots i { width: 0.4rem; height: 0.4rem; border-radius: 50%; background: var(--color-border-strong); }
  .photo-carousel .dots i.current { background: var(--color-accent); }
</style>

<script>
  {
    let gallery = document.currentScript
    while (gallery && !gallery.matches(".attachment-gallery")) gallery = gallery.previousElementSibling

    if (gallery) {
      const make = (tag, className, text = "") => Object.assign(document.createElement(tag), { className, textContent: text })
      const carousel = make("div", "photo-carousel")
      const previous = make("button", "previous")
      const next = make("button", "next")
      const count = make("span", "count")
      const dots = make("div", "dots")
      const total = gallery.children.length
      const current = () => Math.round(Math.abs(gallery.scrollLeft) / gallery.clientWidth)
      const go = index => gallery.scrollTo({ left: gallery.children[index].offsetLeft, behavior: "smooth" })

      const update = () => {
        const index = current()
        count.textContent = `${index + 1}/${total}`
        previous.disabled = index === 0
        next.disabled = index === total - 1
        ;[...dots.children].forEach((dot, i) => dot.classList.toggle("current", i === index))
      }

      previous.type = next.type = "button"
      previous.ariaLabel = "Previous photo"
      next.ariaLabel = "Next photo"
      previous.addEventListener("click", () => go(current() - 1))
      next.addEventListener("click", () => go(current() + 1))
      dots.append(...Array.from({ length: total }, () => make("i", "")))

      // The frame takes the shape of the tallest photo, up to 4:5. The rest fit inside it
      const photos = [...gallery.querySelectorAll("img")]
      const frame = () => {
        const shapes = photos.filter(photo => photo.naturalWidth).map(photo => photo.naturalWidth / photo.naturalHeight)
        if (shapes.length) carousel.style.setProperty("--frame", Math.max(0.8, Math.min(...shapes)))
      }
      photos.forEach(photo => {
        photo.loading = "eager"
        photo.addEventListener("load", frame)
      })
      frame()

      gallery.before(carousel)
      carousel.append(gallery, previous, next, count, dots)
      gallery.tabIndex = 0
      gallery.addEventListener("scroll", update, { passive: true })
      update()
    }
  }
</script>
```

## A before and after slider

Lays one photo over another, with a handle to drag between them. It's good for photo edits, restorations, gardens and building work. Add a gallery of exactly two photos taken from the same spot, before then after, and put the snippet below it:

```html
<!-- Put this below a gallery of two photos: before, then after. It uses the nearest one above it -->
<style>
  .before-after { position: relative; overflow: hidden; margin-block: 1.5rem; border-radius: 0.5rem; --split: 50%; }
  .before-after img { display: block; width: 100%; max-height: none; aspect-ratio: 3 / 2; object-fit: cover; margin: 0; border-radius: 0; }
  .before-after img + img { position: absolute; inset: 0; height: 100%; clip-path: inset(0 0 0 var(--split)); }
  .before-after::after { content: ""; position: absolute; inset-block: 0; left: var(--split); width: 2px; translate: -50%; background: #fff; pointer-events: none; }
  .before-after span { position: absolute; top: 50%; left: var(--split); display: grid; place-items: center; width: 2.5rem; height: 2.5rem; translate: -50% -50%; border-radius: 50%; background: #fff; color: #111; font: 1rem/1 system-ui; pointer-events: none; z-index: 1; }
  .before-after input { position: absolute; inset: 0; width: 100%; height: 100%; margin: 0; opacity: 0; cursor: ew-resize; touch-action: pan-y; }
  .before-after:focus-within span { outline: 3px solid var(--color-accent); }
</style>

<script>
  {
    let gallery = document.currentScript
    while (gallery && !gallery.matches(".attachment-gallery")) gallery = gallery.previousElementSibling
    const photos = gallery ? [...gallery.querySelectorAll("img")].slice(0, 2) : []

    if (photos.length === 2) {
      const slider = Object.assign(document.createElement("div"), { className: "before-after" })
      const handle = Object.assign(document.createElement("span"), { textContent: "↔" })
      const range = Object.assign(document.createElement("input"), { type: "range", min: 0, max: 100, value: 50, ariaLabel: "Compare the two photos" })
      range.addEventListener("input", () => slider.style.setProperty("--split", `${range.value}%`))
      slider.append(...photos, handle, range)
      gallery.replaceWith(slider)
    }
  }
</script>
```

Both photos are cropped to 3:2. If yours are upright, change `aspect-ratio: 3 / 2` to `2 / 3`.

## A bookshelf

Shows the covers of the books you list. Put one book on each line: the title, the author, the ISBN, and a link if you've written about it. You'll find the ISBN above the barcode on the back of the book.

If you've set yourself a reading goal, put it in `data-goal` and a ring above the covers shows how far you've got. It counts the books on the shelf, so it moves on when you add one. If you don't want it, delete `data-goal="24"`.

```html
<div class="bookshelf" data-goal="24">
  <script type="text/plain">
    To the Lighthouse | Virginia Woolf | 9780141183411
    Pride and Prejudice | Jane Austen | 9780141439518 | https://example.com/pride-and-prejudice
    The Old Man and the Sea | Ernest Hemingway | 9780099908401
  </script>
</div>

<style>
  .bookshelf { display: grid; grid-template-columns: repeat(auto-fill, minmax(7.5rem, 1fr)); gap: 1.5rem; margin-block: 1.5rem; }
  .bookshelf .book { color: inherit; font-size: 0.85em; line-height: 1.35; text-decoration: none; }
  .bookshelf .cover { position: relative; display: grid; place-items: center; overflow: hidden; aspect-ratio: 2 / 3; margin-bottom: 0.5rem; padding: 0.75rem; border-radius: 0.25rem; background: var(--color-bg-sunken); text-align: center; }
  .bookshelf .cover img { position: absolute; inset: 0; width: 100%; height: 100%; max-height: none; object-fit: cover; margin: 0; border-radius: 0; }
  .bookshelf a.book:hover .title { text-decoration: underline; }
  .bookshelf span { display: block; }
  .bookshelf .author { color: var(--color-text-muted); }
  .bookshelf .goal { grid-column: 1 / -1; display: flex; align-items: center; gap: 1rem; margin: 0; }
  .bookshelf .ring { display: grid; place-items: center; width: 5rem; aspect-ratio: 1; border-radius: 50%; background: radial-gradient(closest-side, var(--color-bg) 79%, transparent 81%), conic-gradient(var(--color-accent) var(--done), var(--color-border) 0); font-weight: 600; }
</style>

<script>
  document.querySelectorAll(".bookshelf").forEach(shelf => {
    const list = shelf.querySelector("script")
    if (!list) return

    const make = (tag, className, text) => Object.assign(document.createElement(tag), { className, textContent: text })

    const books = list.textContent.trim().split("\n").map(line => {
      const [title, author = "", isbn = "", link] = line.split("|").map(part => part.trim())
      const book = make(link ? "a" : "div", "book", "")
      const cover = make("div", "cover", title)
      if (link) book.href = link

      if (isbn) {
        const image = Object.assign(document.createElement("img"), { alt: "", loading: "lazy" })
        image.addEventListener("error", () => image.remove())
        image.src = `https://covers.openlibrary.org/b/isbn/${isbn.replace(/[^0-9X]/gi, "")}-M.jpg?default=false`
        cover.append(image)
      }

      book.append(cover, make("span", "title", title), make("span", "author", author))
      return book
    })
    shelf.replaceChildren(...books)

    const { goal } = shelf.dataset
    if (goal) {
      const done = `${Math.min(100, Math.round(books.length / goal * 100))}%`
      const ring = make("span", "ring", done)
      const progress = make("p", "goal", "")
      ring.style.setProperty("--done", done)
      progress.append(ring, `${books.length} of ${goal} books this year`)
      shelf.prepend(progress)
    }
  })
</script>
```

Covers come from [Open Library](https://openlibrary.org). A book it has no cover for shows its title instead, and the ISBN of another edition will often find one.

For separate shelves, such as what you're reading and what you've finished, make a snippet for each. Do the same each January if you're counting towards a goal, such as `books-2026` and `books-2027`.

Goodreads and StoryGraph don't let other websites read your shelves, so this is a list you keep yourself.

## Your GitHub projects

Shows the public projects you've worked on most recently, with their descriptions, languages and stars. Change `data-user` to your GitHub username, and `data-count` to the number you want:

```html
<ul class="github-projects" data-user="your-username" data-count="4"></ul>

<style>
  .github-projects.github-projects { margin: 1.5rem 0; padding: 0; list-style: none; }
  .github-projects li { margin: 0; padding: 0.9rem 0; border-top: 1px solid var(--color-border); }
  .github-projects li:last-child { border-bottom: 1px solid var(--color-border); }
  .github-projects p { margin: 0.2rem 0; }
  .github-projects small { color: var(--color-text-muted); }
</style>

<script>
  document.querySelectorAll(".github-projects").forEach(async list => {
    const { user, count } = list.dataset
    const response = await fetch(`https://api.github.com/users/${user}/repos?sort=pushed&per_page=50`)
    if (!response.ok) return

    const make = (tag, properties) => Object.assign(document.createElement(tag), properties)
    const projects = (await response.json()).filter(project => !project.fork).slice(0, count)

    list.replaceChildren(...projects.map(project => {
      const updated = new Date(project.pushed_at).toLocaleDateString(undefined, { day: "numeric", month: "long" })
      const stars = project.stargazers_count && `★ ${project.stargazers_count}`
      const row = make("li")
      row.append(make("a", { href: project.html_url, textContent: project.name }))
      if (project.description) row.append(make("p", { textContent: project.description }))
      row.append(make("small", { textContent: [project.language, stars, `Updated ${updated}`].filter(Boolean).join(" · ") }))
      return row
    }))
  })
</script>
```

Projects you've forked from someone else are left out. GitHub limits how often each reader can ask, so if someone reloads the page dozens of times in an hour the list will be empty until the hour is up.

## A random post button

Takes your reader to something from your archive, which is a nice way to bring old posts back to life.

```html
<p><button type="button" class="random-post" data-skip="about contact">Surprise me</button></p>

<style>
  .random-post { padding: 0.75em 1.5em; border: 0; border-radius: 99px; font: inherit; cursor: pointer; background: var(--color-button-bg); color: var(--color-button-text); }
  .random-post:hover { background: var(--color-button-hover); }
</style>

<script>
  document.querySelectorAll(".random-post").forEach(button => {
    button.addEventListener("click", async () => {
      const response = await fetch("/sitemap.xml")
      const sitemap = new DOMParser().parseFromString(await response.text(), "text/xml")
      const skip = ["", location.pathname.slice(1), ...button.dataset.skip.split(" ")]
      const links = [...sitemap.querySelectorAll("loc")].map(loc => loc.textContent)
        .filter(link => !skip.includes(new URL(link).pathname.slice(1)))

      if (links.length) location.href = links[Math.floor(Math.random() * links.length)]
    })
  })
</script>
```

It picks from everything on your blog, pages included. List the slugs of the pages you'd rather it left out in `data-skip`, with a space between each.

## Your Bluesky, Mastodon or omg.lol posts

There's a recipe for this in [Custom code recipes](custom-code-recipes.md#showing-your-bluesky-mastodon-or-omglol-posts). It goes in body code rather than a snippet.
