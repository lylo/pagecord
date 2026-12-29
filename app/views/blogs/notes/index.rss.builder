xml.instruct! :xml, version: "1.0"
xml.rss version: "2.0" do
  xml.channel do
    xml.title notes_feed_title(@blog)
    xml.description notes_feed_title(@blog)
    xml.link blog_home_url(@blog)

    @notes.each do |note|
      xml.item do
        xml.description do
          xml.cdata! note_feed_content(note)
        end
        xml.pubDate note.created_at.to_fs(:rfc822)
        xml.link note_url_for(note)
        xml.guid note_url_for(note)
      end
    end
  end
end
