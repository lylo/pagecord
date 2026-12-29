module NotesHelper
  def note_text(note, link_options = {})
    text = h(note.text)
    return text unless note.blog.user.subscribed?

    text = auto_link(text, link: :urls, html: link_options, sanitize: false)
    text = Html::ExternalLinksInNewTab.new(note.blog).transform(text) if note.blog.external_links_in_new_tab?
    text.html_safe
  end

  def note_feed_content(note)
    Html::ImageUnfurl.new.transform(note_text(note))
  end

  def notes_frame_id(page, filters)
    [ "notes", *filters.values, "page", page ].join("-")
  end

  def notes_feed_title(blog)
    "#{blog.display_name} - #{t("notes.title")}"
  end
end
