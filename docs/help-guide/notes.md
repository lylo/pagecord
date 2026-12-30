---
title: "Notes"
published: true
published_at: 2026-12-29T00:00:00+00:00
---

A note is a short update of up to 280 characters: what you're reading, where you are, what's for lunch. It's for the little things you might otherwise put on social media, kept on your own blog instead.

There's no title to think up and nothing to polish, and notes keep your blog alive between posts.

You choose where notes appear on your blog, and they're kept apart from your posts. They won't appear in your list of posts or your main RSS feed, and they're never emailed to your subscribers.

## Turning notes on

1. Go to **Settings** → **Blog Settings**
2. Tick the box under **Notes**
3. Click **Update**

**Notes** then appears in the app's menu. Your notes don't show on your blog until you add them to a page.

## Posting a note

1. Click **Notes** in the menu
2. Write your update. The counter shows how much of the 280 characters you've used
3. Click **Share**

Notes are plain text on a single line, so there's no formatting. Emoji are fine. If you have a Premium subscription, any web addresses you include become links, and long ones are shortened on your blog.

Include a link to a song, video or image and your blog shows it below the text, on any plan. If the link is at the end of the note, the address itself is hidden. Each note shows one. See [Media embeds](media-embeds.md) for the sites that work.

## Posting by email

Add `+notes` to your [delivery address](posting-by-email.md), just before the `@`. So `myblog_abc123@post.pagecord.com` becomes `myblog_abc123+notes@post.pagecord.com`.

Write your note in the subject line and leave the body empty, or write it in the body. If you fill in both, the body is used. Anything over 280 characters is cropped, and attachments are left out.

If your email app adds a signature, that counts as the body, so remove it before you send.

## Editing and deleting

You can edit a note for an hour after you post it. Click **Edit** beneath it, make your change and click **Save**.

You can delete a note at any time with the trash icon. This can't be undone.

## Showing notes on your blog

Add this [dynamic variable](dynamic-variables-for-pages.md) to any page to list your notes, newest first:

```javascript
{{ notes }}
```

To give your notes a page of their own:

1. Go to **Pages** and create a new page
2. Give it a title, such as "Notes" or "Lately", and an introduction if you want one
3. Add `{{ notes }}` on a line of its own
4. Publish the page, then [add it to your navigation](setting-up-navigation.md)

It's an ordinary page, so you can edit it and change its address like any other.

To show only your latest note, on a custom home page for example, add a limit:

```javascript
{{ notes | limit: 1 }}
```

To show the notes from one year, on an archive page for example, add the year:

```javascript
{{ notes | year: 2026 }}
```

Use `sort: asc` to show the oldest first, so a year reads like a diary:

```javascript
{{ notes | year: 2026 | sort: asc }}
```

Every note also has a page of its own, which you can share. Click the date beneath a note to open it. Search engines are asked not to list these pages.

Visits to a single note aren't counted in your [analytics](analytics.md). Visits to the page that lists your notes are, like any other page.

## Following notes by RSS

Notes have a separate feed, so readers can choose to follow them:

```javascript
https://yourusername.pagecord.com/notes.rss
```

In the feed, a link to an image shows the picture, and links to songs and videos stay as links.

Feed readers won't find this feed by themselves: someone who enters your blog's address gets your posts, as usual. If you'd like people to follow your notes, link to the feed from the page that shows them.

See [RSS feeds](rss-feeds.md) for more.

## Turning notes off

Untick the box under **Notes** in Blog Settings. The feed, the pages for single notes and anything added with `{{ notes }}` disappear from your blog. The page you added them to stays, so you may want to hide it.

Nothing is deleted. Turn notes back on and everything returns as it was. While they're off, **Notes** leaves the app's menu, but you can still look through your notes and delete them at `pagecord.com/app/notes`. Your notes are also included when you [export your blog](exporting-your-blog.md), even while they're off.

## Styling notes

See [Styling notes](custom-css.md#styling-notes) in the Custom CSS Guide.
