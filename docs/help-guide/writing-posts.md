---
title: "Writing posts"
published: true
published_at: 2025-12-18T11:49:59+00:00
---

Everything you need to know about creating and formatting posts in Pagecord.

<div>
{{ table_of_contents | heading: "Table of Contents" }}
</div>

## The editor

Pagecord uses a rich text editor with Markdown support. You can use the toolbar, keyboard shortcuts, or type Markdown directly.

### **Keyboard shortcuts**

```javascript
Bold Cmd/Ctrl + B
Italic Cmd/Ctrl + I
Link Cmd/Ctrl + K
```

Cmd/Ctrl + S saves your draft, or updates a published post. See [Keyboard shortcuts](keyboard-shortcuts.md) for the rest.

### **Markdown shortcuts**

The editor recognises Markdown as you type:

```javascript
*italic* or _italic_
**bold** or __bold__

## Heading 2
### Heading 3
#### Heading 4

- Bullet list
- Another item

1. Numbered list
2. Another item

> Blockquote

`inline code`
```

Callouts and footnotes are supported too, in the editor and in Markdown. Each has its own guide: see [Callouts](callouts.md) and [Footnotes](footnotes.md).

For code blocks, use triple backticks. You can specify a language for syntax highlighting:

```ruby
```ruby
def hello
puts "Hello, world!"
end
``
```

### Linking to your own posts

Highlight some text, press Cmd/Ctrl + K or click the link button in the toolbar, then click the search icon. Your latest posts are listed first. Type a few words to search all your published posts and pages, then pick one, or press Enter to choose the first result. The back arrow returns you to the URL field.

If nothing is highlighted, the post's title is added as the link text.

### Adding images

Drag and drop images directly into the editor, or click the attachment icon (paperclip) in the toolbar. See [Image size and quality](#image-size-and-quality) for tips on preparing your photos.

### Alt text and captions

Alt text is a short description of an image. Screen readers read it aloud in place of the image, and search engines use it too. It isn't shown on the page.

To add alt text, click an image in the editor, then click the **ALT** button next to the trash icon. Describe the image and click **Save**.

A caption is different: it's shown underneath the image for everyone to read. Click below an image in the editor to add one. If an image has a caption but no alt text, the caption is used as its alt text. An image with neither has no alt text at all, rather than a generic placeholder that tells a screen reader user nothing.

Writing in Markdown? See [Obsidian](obsidian.md#images-and-alt-text) for the syntax, which works the same way in the [CLI](pagecord-cli.md) and the [API](api.md).

### Image size and quality

You don't need to worry too much about preparing your images. Pagecord automatically resizes and optimises every image for the web, converting it to WebP and serving the right size for where it appears – smaller for thumbnails and galleries, up to 1600 pixels wide for the full view. Images are only ever scaled down, never up.

For the best results, export your photos at around 1600 pixels on the longest edge. Anything larger will simply be scaled down to fit, so there's no benefit to uploading huge files. This resolution stays sharp on desktop monitors and high-resolution phone screens alike. The maximum file size per image is 10MB, though at these dimensions you'll rarely come close.

### Location data in photos

Phones and cameras often record where a photo was taken. Pagecord removes this location data from every JPEG, PNG and WebP photo you upload, whether you add it in the editor, send it by email, post it through the API or use it as your avatar. Other details, such as the camera model and exposure settings, are kept, and the image itself isn't changed.

The location is removed a few seconds after the upload finishes. To be certain a photo never reaches Pagecord with its location, remove it before uploading – most phones offer this in their share options.

### Image galleries

To create a gallery, click the paperclip icon in the toolbar and select multiple images at once. You can also drag multiple photos straight into the editor. Either way, they'll be arranged in a grid automatically.

If you have two or four images, they display in a 2-column grid. For three or more, they'll be arranged in a 3-column grid. Larger galleries wrap onto new rows, always with a maximum of three images per row. Aspect ratios are preserved throughout, so your photos won't get cropped or stretched.

Want to add more images to an existing gallery? Just drag a new photo over an existing one and it will be added to the gallery group.

### Upload allowance

Classic includes 20 uploads, counted across everything you've written and every blog on your account. Images and audio both count towards it. The editor shows how many you've used, and the count goes down again if you remove one from a post.

- A post that takes you past 20 is still saved in full. It's the next upload that's refused
- Nothing is ever deleted or hidden when you reach the limit, and your avatar doesn't count
- Removing an upload from a post frees it up again, but deleting the whole post doesn't
- Images embedded from a URL elsewhere on the web don't count. See [Media embeds](media-embeds.md)
- Video is the exception: uploading it needs Premium
- Premium has a much bigger allowance

## Post Titles

Titles are optional on posts, but required on pages (except the home page, which is a special case). Leave the title field blank if you want a title-free post.

Title-free posts work well for:

- Quick thoughts or observations
- Photos
- Quotes
- Short updates

## Excerpt breaks

If you want to show only the beginning of a post on your blog home page, add an excerpt break. See [Using excerpt breaks](excerpt-breaks.md) for details.

## Link posts

To make a post's title link to another page on the web, Daring Fireball style, set a link URL. See [Link posts](link-posts.md) for details.

## Word count

Open the post settings (the cog above the editor, or Cmd/Ctrl + .) to see the word count, character count and reading time for what you've written. They're worked out each time you open the settings.

Only your writing is counted: images, audio, embeds and their captions are left out. An emoji counts as one character, and reading time assumes 230 words a minute. The same figures appear in the settings for pages and your home page.

## Tags

Add tags to organise your posts by topic. Readers can click a tag to see all posts with that tag.

To add tags, open the post settings (the cog above the editor, or Cmd/Ctrl + .) and fill in **Tags**.

Tags appear at the bottom of your post and in your blog's tag list.

### Managing tags

Click the tag icon at the top of your posts list to go to the tag management screen. You can rename, merge or delete tags from here.

## Scheduling posts

Want to publish later? Open the post settings and set a future **Publication Time**. The post will go live at that time.

## Drafts

Posts are saved as drafts automatically in your browser as you write, but you should click **Save Draft** to return to it later. Draft posts appear at the top of your post list.

To see how a draft looks on your blog, click the preview icon next to it. The preview opens on your blog's own address and works without logging in, so you can share the link with anyone you'd like to read the post before it's published. Once the post is live, the link takes you to the published post.

## Changing the post slug

A slug is the end part of the URL that looks like `/my-first-post`. This is set automatically when you create a post, but you can change it in the **Slug** field of the post settings.

## Setting the language for a post

By default, posts use the language set on your blog. If you write a post in a different language, you can override this per post.

Use **Post Language** in the post settings to choose a language for that post. To revert to the blog default, select the blank "Use blog default" option.

The post language is used for the `lang` attribute in your HTML and helps browsers and screen readers render text correctly.

## Hidden posts

You can hide a post from your blog feed while keeping it accessible via its direct link. This is useful for posts you want to share privately or keep as a reference without showing them on your blog.

To hide a post, open the post settings and check "Hide this post on my blog".

Hidden posts are never included in weekly email digests, but if your subscribers get individual emails, you can still send a hidden post to them.

## Canonical URLs

If you're cross-posting content from another site, you can set a canonical URL to tell search engines where the original version lives. This helps avoid duplicate content issues.

To set a canonical URL, fill in **Canonical URL** in the post settings.

## Deleting posts

To delete a post, open the post settings and click **Delete post**. Deleted posts are moved to the trash and kept for 30 days, so you can restore them if you change your mind.
