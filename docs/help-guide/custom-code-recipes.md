---
title: "Custom code recipes"
published: true
published_at: 2026-08-10T08:10:57+00:00
---

These are custom code snippets you can paste straight into **Settings** → **Custom Code**. Each one is self-contained, so take only the ones you want.

Want something on just one page? See [Snippet recipes](snippet-recipes.md).

Read [Adding custom code](custom-code.md) first if you haven't already, particularly the section on writing your own scripts. Pagecord uses Turbo, so a script written the ordinary way will run once and then quietly stop working.

If you build a fun recipe, [please let me know](https://help.pagecord.com/support) and I'll consider adding it to this page.

> Note: These recipes run on every page of your blog. If one of them misbehaves, untick **Head code, body code and snippets enabled** to switch your code off without deleting it. Customer support for writing or debugging custom code is not possible.

<div>
{{ table_of_contents | heading: "Table of Contents" }}
</div>

---

## Using more than one recipe

Recipes stack. Paste them one after another, each keeping its own `<script>` tags:

```html
<script>
if (!window.copyButtonsReady) {
  // the first recipe
}
</script>

<script>
if (!window.tableOfContentsReady) {
  // the second recipe
}
</script>
```

Browsers run the blocks in the order you paste them, and separate blocks share the same global scope, so the `window` flag each recipe sets to avoid running twice still does its job.

You could merge everything into one `<script>` block instead, and it would work, but keeping them separate is safer. Each block is compiled on its own, so a typo in one recipe stops that recipe rather than all of them.

Don't put a `<script>` inside another one. The browser ends the outer block at the first `</script>` it finds, and the rest of your code spills onto the page as text.

The 64KB body code limit applies to the whole box rather than to each snippet. Every recipe here, pasted together, comes to around 18KB, so there's plenty of room.

## A copy button for code blocks

Adds a Copy button to the corner of every code block, which is handy if you write posts containing code. This goes in **Body code**:

```javascript
<script>
if (!window.copyButtonsReady) {
  window.copyButtonsReady = true;

  function addCopyButtons() {
    document.querySelectorAll(".post-body pre").forEach(function (block) {
      if (block.parentElement.classList.contains("copy-wrapper")) return;

      // Wrap the code block so the button can sit beside it rather than inside it
      const wrapper = document.createElement("div");
      wrapper.className = "copy-wrapper";
      wrapper.style.position = "relative";
      block.parentNode.insertBefore(wrapper, block);
      wrapper.append(block);

      const button = document.createElement("button");
      button.className = "copy-code";
      button.textContent = "Copy";
      button.style.cssText = "position:absolute;top:0.5rem;right:0.5rem;cursor:pointer;" +
        "font-size:0.75rem;padding:0.15rem 0.5rem;border-radius:0.25rem;" +
        "border:1px solid var(--color-border);background:var(--color-bg);color:var(--color-text-light)";

      button.addEventListener("click", function () {
        navigator.clipboard?.writeText(block.innerText);
        button.textContent = "Copied";
        setTimeout(function () { button.textContent = "Copy"; }, 2000);
      });

      wrapper.append(button);
    });
  }

  document.addEventListener("turbo:load", addCopyButtons);
  document.addEventListener("turbo:frame-load", addCopyButtons);
}
</script>
```

The button lives in a wrapper alongside the code block rather than inside it, so syntax highlighting can't destroy it. The code is read when the button is clicked, which means it always matches what the reader can see, and the word "Copy" never ends up on the clipboard.

If you put the button inside the `<pre>` instead, it works some of the time and not others, depending on whether highlighting happened to run before or after your script. When it loses that race the button disappears and the word "Copy" is left stranded at the end of your code.

## A table of contents for posts

Adds a linked contents list to the top of any post with a few headings in it, which is useful if you write long articles. Pages have a `{{ table_of_contents }}` variable for this, but posts don't, because it would end up in your RSS feed and your newsletter. Building it after the page loads avoids that. This goes in **Body code**:

```javascript
<script>
if (!window.tableOfContentsReady) {
  window.tableOfContentsReady = true;

  document.addEventListener("turbo:load", function () {
    if (document.body.dataset.pageType !== "post") return;
    if (document.querySelector(".toc")) return;

    const headings = document.querySelectorAll(".post-body h2, .post-body h3");
    if (headings.length < 3) return;

    const toc = document.createElement("details");
    toc.className = "toc";
    toc.open = true;
    toc.style.cssText = "margin:2rem 0;padding:0.75rem 1rem;font-size:0.875em;border-radius:0.5rem";

    const summary = document.createElement("summary");
    summary.textContent = "Contents";
    summary.style.cssText = "cursor:pointer;color:var(--color-text-light)";
    toc.append(summary);

    const list = document.createElement("ol");
    list.style.cssText = "margin:0.5rem 0 0;padding-left:1.25rem";

    headings.forEach(function (heading, index) {
      // Older posts may not have been given a heading anchor yet
      if (!heading.id) heading.id = "section-" + (index + 1);

      const item = document.createElement("li");
      if (heading.tagName === "H3") item.style.marginLeft = "1rem";

      const link = document.createElement("a");
      link.href = "#" + heading.id;
      link.textContent = heading.textContent.trim();

      item.append(link);
      list.append(item);
    });

    toc.append(list);

    // Above the first heading, so your opening paragraphs stay at the top
    headings[0].before(toc);
  });
}
</script>
```

Pagecord gives every heading in a post an `id` when you save it, so the links have something to point at without you doing anything. Posts written a long time ago might not have them, so the script falls back to numbering the sections itself.

It only runs on single posts, which is why there's no `turbo:frame-load` here. Posts with fewer than three headings are left alone, so short posts stay clean. It picks up `h2` and `h3` – add `h4` to the selector if your posts go deeper – and it starts open, so remove `toc.open = true` if you'd rather readers had to click.

To show it on one post only, replace the line that checks `pageType` with this one, using the last part of your post's URL:

```javascript
if (document.body.dataset.slug !== "my-post") return;
```

## A copy link button for headings

This recipe shows a button in the margin when you hover over a heading. Clicking it copies the address of that section to the clipboard, and a small notice in the corner of the page confirms it. This goes in **Body code**:

```html
<style>
.post-body :is(h1, h2, h3, h4) { position: relative; --heading-link-size: 2rem; }

.heading-link {
  position: absolute;
  left: calc(-1 * (var(--heading-link-size) + 0.5rem));
  top: 0.5lh;
  translate: 0 -50%;
  display: grid;
  place-items: center;
  width: var(--heading-link-size);
  height: var(--heading-link-size);
  border-radius: 0.35rem;
  color: inherit;
  background: color-mix(in srgb, currentColor 8%, transparent);
  opacity: 0;
  transition: 0.15s;
}

.heading-link svg { width: 55%; height: 55%; opacity: 0.7; }

:is(h1, h2, h3, h4):hover .heading-link, .heading-link:focus-visible { opacity: 1; }

.heading-link:hover { background: color-mix(in srgb, currentColor 18%, transparent); }

.heading-toast {
  position: fixed;
  right: 1.5rem;
  bottom: 1.5rem;
  display: flex;
  align-items: center;
  gap: 0.5rem;
  padding: 0.75rem 1rem;
  border-radius: 0.5rem;
  background: var(--color-text);
  color: var(--color-bg);
  font-size: 0.875rem;
  opacity: 0;
  translate: 0 0.5rem;
  animation: heading-toast 2.5s;
  pointer-events: none;
}

@keyframes heading-toast { 10%, 90% { opacity: 1; translate: none; } }

@media (max-width: 52rem) { .heading-link { display: none; } }
</style>

<script>
if (!window.headingLinksReady) {
  window.headingLinksReady = true;

  const icon = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M10 13a5 5 0 0 0 7 0l3-3a5 5 0 0 0-7-7l-1 1"/><path d="M14 11a5 5 0 0 0-7 0l-3 3a5 5 0 0 0 7 7l1-1"/></svg>';

  const toast = document.createElement("div");
  toast.className = "heading-toast";
  toast.innerHTML = icon + "Copied link to clipboard";

  document.addEventListener("turbo:load", function () {
    if (document.body.dataset.pageType === "index") return;

    document.querySelectorAll(".post-body :is(h1, h2, h3, h4)[id]").forEach(function (heading) {
      if (heading.querySelector(".heading-link")) return;

      const link = document.createElement("a");
      link.className = "heading-link";
      link.href = "#" + heading.id;
      link.title = "Copy link to this section";
      link.innerHTML = icon;

      link.addEventListener("click", function (event) {
        event.preventDefault();
        navigator.clipboard?.writeText(link.href);

        // Adding the toast to the page starts its animation, and adding it again restarts it
        document.body.append(toast);
      });

      heading.prepend(link);
    });
  });
}
</script>
```

Pagecord gives every heading an `id` when you save a post, so what the button copies is the address of the post with `#` and that id on the end.

The button borrows its colour from the heading, so it looks right on any theme without adjusting. It's a fixed size rather than one that grows with the heading: change `--heading-link-size` and both the icon and the gap follow it. It picks up `h1` to `h4` – add `h5` and `h6` to the selectors in both the style and the script if your posts go deeper.

If your theme sets its own heading sizes and you'd rather keep the tweak in **Custom CSS**, the rule needs to be more specific than the one above, because body code is read after your stylesheet:

```css
.blog .post-body :is(h1, h2, h3, h4) { --heading-link-size: 1.25rem; }
```

It's hidden on narrow screens, where there's no margin for it to sit in and no mouse to hover with, and it stays off your home page, where a link to a section of one post among many isn't much use.

## Showing webmentions

[Webmentions](https://indieweb.org/Webmention) let other sites tell you when they've linked to your post. Pagecord already marks your posts up with microformats, so this is a natural fit. There are three steps.

**1. Sign up at [webmention.io](https://webmention.io).** It signs you in using your own blog address, which needs a `rel="me"` link pointing at somewhere it can verify you, like GitHub. Pagecord adds one automatically for every social link in your navigation apart from RSS and Web, so adding a GitHub link in **Settings** → **Navigation** is enough. If you'd rather not show the icon, add the link in **Head code** instead, as described in [Adding custom code](custom-code.md).

**2. Advertise your endpoints.** This goes in **Head code**:

```html
<link rel="webmention" href="https://webmention.io/yourblog.pagecord.com/webmention">
<link rel="pingback" href="https://webmention.io/yourblog.pagecord.com/xmlrpc">
```

Replace `yourblog.pagecord.com` with your own blog address, and use your custom domain if you have one. It has to be the same address you signed in to webmention.io with, because that's the account mentions are collected under. Sign in with the address your posts are actually published at, or nothing will reach you.

**3. Show them on your posts.** webmention.io only collects mentions, so nothing appears on your blog until you ask for them. This goes in **Body code**:

```javascript
<script>
if (!window.webmentionsReady) {
  window.webmentionsReady = true;

  document.addEventListener("turbo:load", async function () {
    if (document.body.dataset.pageType !== "post") return;
    if (document.querySelector(".webmentions")) return;

    const footer = document.querySelector("article footer");
    if (!footer) return;

    const target = document.querySelector("link[rel=canonical]")?.href || location.href;

    try {
      const response = await fetch("https://webmention.io/api/mentions.jf2?per-page=100&target=" + encodeURIComponent(target));
      if (!response.ok) return;

      const mentions = (await response.json()).children || [];
      if (!mentions.length) return;

      // One entry per person, since the same site often mentions you more than once
      const people = new Map();
      for (const mention of mentions) {
        const name = mention.author?.name || new URL(mention.url).hostname;
        if (!people.has(name)) people.set(name, mention.url);
      }

      const shown = [...people].slice(0, 10);
      const hidden = people.size - shown.length;

      const list = document.createElement("p");
      list.className = "webmentions";
      list.style.cssText = "margin-top:1.5rem;font-size:0.875em;color:var(--color-text-light)";
      list.append(people.size === 1 ? "1 mention from around the web: " : people.size + " mentions from around the web: ");

      // Built up node by node rather than with innerHTML: these names come from
      // other people's websites, and must never be treated as HTML
      shown.forEach(function ([name, url], index) {
        if (index) list.append(", ");
        const link = document.createElement("a");
        link.href = url;
        link.rel = "nofollow ugc";
        link.textContent = name;
        list.append(link);
      });

      if (hidden) list.append(" and " + hidden + " others");

      // After the footer, not inside it: the footer is a flex row
      footer.after(list);
    } catch (error) {
      // Leave the post exactly as it was if webmention.io can't be reached
    }
  });
}
</script>
```

It asks for the canonical address of the post, which is what other sites link to, and adds nothing at all when there are no mentions yet. Some mentions arrive without an author name, so those fall back to the name of the site they came from. Repeat mentions from the same person are counted once, and only the first ten are named.

Note that the names are added to the page one node at a time rather than with `innerHTML`. They come from other people's websites, so treating them as HTML would let someone else run code on your blog. It's worth keeping that shape if you adapt this.

**Where mentions actually come from.** Once all this is in place your posts will still look exactly the same, because a webmention has to be sent to you by another site, and most sites don't send them. Other blogs that support webmentions will do it on their own. Social networks won't, so you need [Bridgy](https://brid.gy), which watches your account and forwards responses to your posts as webmentions. Connect the account you already have, and ignore the option to connect your site directly to the fediverse – that's a different service that turns your blog into its own social account. Bridgy supports Mastodon, Bluesky, Flickr, GitHub and Reddit. It no longer supports Twitter/X, and LinkedIn was never supported.

Posting a link to your blog doesn't create a mention by itself. Bridgy sends one when somebody likes, boosts or replies to that post, so nothing appears until someone responds. If you want to see it working without waiting, like your own post from a second account.

## Showing your Bluesky, Mastodon or omg.lol posts

Show your latest short posts as cards on a page of your blog. You need two snippets: the cards, which are the same for everyone, and a script for the platform you post on. Both go in **Body code**, and the order doesn't matter.

First, create a page with the slug `notes`. You can write an introduction on it, and the cards will appear underneath. If you'd like a different slug, change `slug` near the top of the cards script.

**1. Add the cards.**

```html
<style>
.notes { display: grid; grid-template-columns: repeat(auto-fill, minmax(min(max(15rem, 40%), 100%), 1fr)); grid-auto-flow: row dense; grid-auto-rows: 4px; column-gap: 1rem; margin-top: 2rem; }
.notes .note { --paper: var(--color-bg); --ink: var(--color-text); --link: var(--color-accent); align-self: start; overflow: hidden; background: var(--paper); color: var(--ink); border: 1px solid var(--color-border); border-radius: 0.25rem; box-shadow: 0 2px 6px -2px color-mix(in srgb, var(--color-accent) 30%, transparent); }
.notes .note-solid { --paper: var(--color-accent); --ink: oklch(from var(--paper) calc((0.6 - l) * 1000) 0 0); --link: var(--ink); border-color: transparent; }
.notes :is(.note-text, .note-meta) { margin: 0; padding: 1rem; overflow-wrap: anywhere; }
.notes .note-text { white-space: pre-line; }
.notes .note-text + .note-meta { padding-top: 0.25rem; }
.notes .note-meta { display: flex; flex-wrap: wrap; gap: 0.25rem 0.875rem; font-size: 0.875em; }
.notes :is(.note-meta a, a.note-attached) { font-weight: inherit !important; }
.notes .note a { color: var(--link) !important; background: none !important; }
.notes .note-meta a { color: inherit !important; opacity: 0.75; text-decoration: none; }
.notes .note-meta a:first-child { margin-right: auto; }
.notes .note-meta a:hover { opacity: 1; text-decoration: underline; }
.notes .note img { display: block; width: 100%; height: auto; margin: 0; padding: 0; border: 0; border-radius: 0; box-shadow: none; }
.notes .note-photos { display: grid; gap: 2px; }
.notes .note a.note-attached { display: block; margin: 0 1rem; overflow: hidden; border: 1px solid var(--color-border); border-radius: 0.25rem; color: inherit !important; text-decoration: none; }
.notes .note a.note-attached:first-child { margin-top: 1rem; }
.notes .note-attached img { aspect-ratio: 1.91; object-fit: cover; }
.notes .note-attached span { display: -webkit-box; margin: 0.625rem 0.75rem; overflow: hidden; overflow-wrap: anywhere; -webkit-box-orient: vertical; -webkit-line-clamp: 6; }
.notes .note-attached strong { display: block; }
</style>

<script>
if (!window.notesReady) {
  window.notesReady = true;

  // The slug of the page to show your notes on
  const slug = "notes";

  // Posts come from another site, so they are added as text, never as HTML
  const make = (tag, className, ...children) => {
    const element = document.createElement(tag);
    if (className) element.className = className;
    element.append(...children);
    return element;
  };

  const linkTo = (url, className, ...children) => {
    const link = make("a", className, ...children);
    if (/^https?:/.test(url)) link.href = url;
    return link;
  };

  const imageOf = ({ src, alt, width, height }) => {
    const image = make("img");
    image.src = src;
    image.alt = alt || "";
    if (width && height) image.style.aspectRatio = width + "/" + height;
    return image;
  };

  // Keeps only the text and links from a post that arrives as HTML
  const partsOf = (html) => {
    const { body } = new DOMParser().parseFromString(html, "text/html");
    body.querySelectorAll(".invisible, .quote-inline").forEach(node => node.remove());
    body.querySelectorAll(".ellipsis").forEach(node => node.append("…"));
    body.querySelectorAll("br").forEach(node => node.replaceWith("\n"));
    body.querySelectorAll("p, h1").forEach(node => node.append("\n\n"));

    const parts = [];
    const texts = document.createTreeWalker(body, NodeFilter.SHOW_TEXT);
    let current;
    while (texts.nextNode()) {
      const { data, parentElement } = texts.currentNode;
      if (parentElement === body && !data.trim()) continue;

      const link = parentElement.closest("a");
      if (link && link === current) parts.at(-1).text += data;
      else parts.push(link ? { url: link.href, text: data } : data);
      current = link;
    }
    return parts;
  };

  // Drops blank space from the end of a post, and a final link that its preview already shows
  const tidy = (parts, preview) => {
    const shown = preview && new URL(preview.url).href;
    while (parts.length) {
      const last = parts.pop();
      if (last.url ? new URL(last.url).href === shown : !last.trim()) continue;
      return [...parts, last.url ? last : last.trimEnd()];
    }
    return parts;
  };

  const counted = (number, one, many) => number + " " + (number === 1 ? one : many);

  const noteFor = ({ url, date, text, html, colour, photos = [], preview, quote, likes, likesUrl, replies }) => {
    const note = make("div", "note");
    note.setAttribute("role", "listitem");
    if (!photos.length && !preview && !quote) note.classList.add("note-solid");
    if (colour) note.style.setProperty("--paper", colour);

    if (photos.length) {
      const link = linkTo(url, "note-photos", ...photos.map(imageOf));
      if (!photos.some(photo => photo.alt)) link.setAttribute("aria-label", "View the original post");
      note.append(link);
    }

    const parts = tidy(html ? partsOf(html) : text, preview);
    if (parts.length) note.append(make("p", "note-text", ...parts.map(part => part.url ? linkTo(part.url, "", part.text) : part)));

    if (preview) {
      const caption = make("span", "", make("strong", "", preview.title || preview.url), new URL(preview.url).hostname);
      note.append(linkTo(preview.url, "note-attached", ...(preview.image ? [imageOf({ src: preview.image })] : []), caption));
    }

    if (quote) {
      const words = quote.html ? tidy(partsOf(quote.html)).map(part => part.text || part).join("") : quote.text;
      note.append(linkTo(quote.url, "note-attached", make("span", "", make("strong", "", quote.name), words)));
    }

    const meta = make("p", "note-meta", linkTo(url, "", new Date(date).toLocaleDateString(undefined, { dateStyle: "medium" })));
    if (likes) meta.append(linkTo(likesUrl, "", counted(likes, "like", "likes")));
    if (replies) meta.append(linkTo(url, "", counted(replies, "reply", "replies")));
    note.append(meta);
    return note;
  };

  // Each note spans as many 4px rows as it is tall, so the columns pack together
  const pack = (list) => {
    const observer = new ResizeObserver(entries => {
      for (const { target } of entries) target.style.gridRowEnd = "span " + Math.ceil((target.offsetHeight + 16) / 4);
    });
    for (const note of list.children) observer.observe(note);
  };

  document.addEventListener("turbo:load", async function () {
    if (document.body.dataset.slug !== slug) return;

    const existing = document.querySelector(".notes");
    if (existing) return pack(existing);

    const body = document.querySelector("article .post-body");
    if (!body) return;

    try {
      const posts = await window.fetchNotes();
      if (!posts.length || body.querySelector(".notes")) return;

      const list = make("div", "notes", ...posts.slice(0, 20).map(noteFor));
      list.setAttribute("role", "list");
      body.append(list);
      pack(list);
    } catch (error) {
      // Leave the page as it was if the posts can't be fetched
    }
  });
}
</script>
```

**2. Add the script for your platform.** Use just one of these.

### Bluesky

Change `you.bsky.social` to your handle:

```javascript
<script>
window.fetchNotes = async function () {
  const handle = "you.bsky.social";

  const response = await fetch("https://public.api.bsky.app/xrpc/app.bsky.feed.getAuthorFeed?filter=posts_no_replies&limit=50&actor=" + handle);
  const { feed } = await response.json();

  const profileUrl = (author) => "https://bsky.app/profile/" + author;
  const postUrl = (author, uri) => profileUrl(author) + "/post/" + uri.split("/").pop();

  // Bluesky sends plain text, and a list of which bytes are links, mentions and hashtags
  const partsOf = ({ text, facets = [] }) => {
    const bytes = new TextEncoder().encode(text);
    const slice = (start, end) => new TextDecoder().decode(bytes.slice(start, end));
    const parts = [];
    let position = 0;

    for (const { index, features: [feature] } of [...facets].sort((a, b) => a.index.byteStart - b.index.byteStart)) {
      const url = feature.uri
        || (feature.did && profileUrl(feature.did))
        || (feature.tag && "https://bsky.app/hashtag/" + encodeURIComponent(feature.tag));
      if (!url || index.byteStart < position) continue;

      parts.push(slice(position, index.byteStart), { url, text: slice(index.byteStart, index.byteEnd) });
      position = index.byteEnd;
    }
    return [...parts, slice(position)];
  };

  // Items with a reason are reposts and pinned posts
  return feed.filter(item => !item.reason).map(({ post }) => {
    const embed = post.embed || {};
    const media = embed.media || embed;
    const images = media.images || (media.thumbnail ? [{ ...media, thumb: media.thumbnail }] : []);
    const quote = [embed.record, embed.record?.record].find(record => record?.author && record.value?.text);
    const url = postUrl(handle, post.uri);

    return {
      url,
      date: post.record.createdAt,
      text: partsOf(post.record),
      photos: images.map(image => ({ src: image.thumb, alt: image.alt, ...image.aspectRatio })),
      preview: media.external && { url: media.external.uri, title: media.external.title, image: media.external.thumb },
      quote: quote && { url: postUrl(quote.author.handle, quote.uri), name: quote.author.displayName || quote.author.handle, text: quote.value.text },
      likes: post.likeCount,
      likesUrl: url + "/liked-by",
      replies: post.replyCount
    };
  });
};
</script>
```

### Mastodon

Change `server` to the server your account is on, and `username` to your name there, without the @:

```javascript
<script>
window.fetchNotes = async function () {
  const server = "https://mastodon.social";
  const username = "you";

  const getJSON = async (path) => (await fetch(server + "/api/v1/accounts/" + path)).json();
  const { id } = await getJSON("lookup?acct=" + username);
  const posts = await getJSON(id + "/statuses?exclude_replies=true&exclude_reblogs=true&limit=20");

  return posts.map(post => {
    const { url, card, spoiler_text: warning } = post;
    const quote = post.quote?.quoted_status;
    const hidden = post.sensitive || warning;

    return {
      url,
      date: post.created_at,
      text: [warning],
      html: warning ? "" : post.content,
      photos: hidden ? [] : post.media_attachments.filter(media => media.preview_url)
        .map(media => ({ src: media.preview_url, alt: media.description, ...media.meta?.small })),
      preview: !hidden && card && { url: card.url, title: card.title, image: card.image },
      quote: !hidden && quote && { url: quote.url, name: quote.account.display_name || quote.account.username, text: quote.spoiler_text, html: quote.spoiler_text ? "" : quote.content },
      likes: post.favourites_count,
      likesUrl: url + "/favourites",
      replies: post.replies_count
    };
  });
};
</script>
```

Posts with a content warning show only the warning, linked to the original. Photos marked as sensitive are left out. A few servers don't let other sites read posts, and nothing will appear if yours is one of them.

### omg.lol

Change `you` to your omg.lol address:

```javascript
<script>
window.fetchNotes = async function () {
  const address = "you";

  const { response } = await (await fetch("https://api.omg.lol/address/" + address + "/statuses/")).json();

  return response.statuses.map(status => ({
    url: "https://status.lol/" + address + "/" + status.id,
    date: status.created * 1000,
    // omg.lol turns a line that starts with a hashtag into a heading, which loses the #
    html: status.emoji + " " + status.rendered_markdown.replaceAll("<h1>", "<h1>#"),
    colour: status.background
  }));
};
</script>
```

Each card uses the background colour of its status.

### Good to know

The latest 20 posts are shown. On Bluesky and Mastodon, replies to other people and reposts are left out, and the like and reply counts link back to the original post.

The cards are fetched by your reader's browser each time they open the page. That means a new post shows up without you doing anything, but the posts aren't part of your blog: they won't be in your RSS feed or your blog's search, and they won't appear for anyone who has JavaScript turned off.

X isn't supported, because it only shares posts with paying developers, using a key that would be visible to anyone who looked at your page.

## A reading progress bar

Show a bar at the top of the page that shows how far the reader has scrolled down. This goes in **Body code**:

```javascript
<script>
if (!window.readingProgressReady) {
  window.readingProgressReady = true;

  // Which page types get a progress bar: "post", "page", "home-page", "index"
  const showOn = ["post", "page"];

  const bar = document.createElement("div");
  bar.className = "reading-progress";
  bar.style.cssText = "position:fixed;top:0;left:0;width:100%;height:4px;z-index:100;" +
    "background:var(--color-accent);transform:scaleX(0);transform-origin:left;pointer-events:none";

  function update() {
    // Turbo swaps the whole body, so the bar needs re-attaching after a visit
    if (!showOn.includes(document.body.dataset.pageType)) {
      if (bar.isConnected) bar.remove();
      return;
    }
    if (!bar.isConnected) document.body.append(bar);

    const scrollable = document.documentElement.scrollHeight - window.innerHeight;
    const progress = scrollable > 0 ? window.scrollY / scrollable : 0;
    bar.style.transform = "scaleX(" + Math.min(1, Math.max(0, progress)) + ")";
  }

  addEventListener("scroll", update, { passive: true });
  addEventListener("resize", update);
  document.addEventListener("turbo:load", update);
  update();
}
</script>
```