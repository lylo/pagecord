module NotesHelper
  def note_text(note, link_options = {})
    link_note_text(note, link_options) { |url| note_link_label(url) }
  end

  def note_feed_content(note)
    Html::ImageUnfurl.new.transform(link_note_text(note))
  end

  def notes_frame_id(page, filters)
    [ "notes", *filters.values, "page", page ].join("-")
  end

  def notes_feed_title(blog)
    "#{blog.display_name} - #{t("notes.title")}"
  end

  private

    def link_note_text(note, link_options = {}, &label)
      text = h(note.text)
      return text unless note.blog.user.subscribed?

      text = auto_link(text, link: :urls, html: link_options, sanitize: false, &label)
      text = Html::ExternalLinksInNewTab.new(note.blog).transform(text) if note.blog.external_links_in_new_tab?
      text.html_safe
    end

    def note_link_label(url)
      address = CGI.unescapeHTML(url).sub(%r{\Ahttps?://(www\.)?}i, "").sub(/[?#].*/, "").chomp("/")
      h(address.truncate(30, omission: "…"))
    end
end
