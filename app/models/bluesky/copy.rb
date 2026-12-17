# The copy of a post that goes to Bluesky: the IndieWeb's "syndicated copy".
class Bluesky::Copy
  include RoutingHelper, Rails.application.routes.url_helpers

  IMAGE_LIMIT = 4
  IMAGE_SIZE = [ 2000, 2000 ]
  CARD_IMAGE_SIZE = [ 1200, 630 ]
  IMAGE_QUALITIES = [ 85, 60, 40 ]

  attr_reader :post

  def initialize(post)
    @post = post
  end

  def to_h
    { text: text, links: links, images: images, card: card, tags: post.tag_list, language: post.effective_locale }
  end

  def text
    whole? ? whole_post[:text] : shortened(post.title.presence || post.text_summary.to_s)
  end

  def links
    whole? ? whole_post[:links] : []
  end

  def images
    whole? ? photos : []
  end

  def card
    { uri: post_url(post), title: post.display_title, description: post.summary(limit: 200), image: card_image }.compact unless whole?
  end

  private
    # An untitled post that Bluesky can show in full: its words fit, and it holds nothing but a few photos.
    def whole?
      return @whole if defined?(@whole)

      @whole = post.title.blank? && whole_post[:text].length <= Bluesky::CHARACTER_LIMIT &&
        attachments.all? { photo?(it) } && attachments.size <= IMAGE_LIMIT && photos.size == attachments.size &&
        (whole_post[:text].present? || photos.any?)
    end

    def whole_post
      @whole_post ||= begin
        text, links = +"", []
        fragment = Nokogiri::HTML5.fragment(post.content.body&.to_html.to_s)
        fragment.css("#{ActionText::Attachment.tag_name}, figure, sup[data-footnote-ref]").remove
        append(fragment, text, links)
        trim(text, links)
        text = captions.join("\n\n") if text.empty?

        { text: text, links: links.select { it[:to] > it[:from] } }
      end
    end

    def append(node, text, links, preformatted: false)
      node.children.each do |child|
        if child.text?
          words = child.text.gsub(/\{\{\s*more\s*\}\}/, "")
          words = words.gsub(/\s+/, " ") unless preformatted
          text << (text.empty? || text.end_with?("\n") ? words.lstrip : words)
        elsif child.name == "br"
          text << "\n"
        elsif child.element?
          from = text.bytesize
          append(child, text, links, preformatted: preformatted || child.name == "pre")

          if child.name == "a" && child["href"].to_s.match?(%r{\Ahttps?://}) && text.bytesize > from
            links << { from: from, to: text.bytesize, uri: child["href"] }
          elsif child.description&.block? && text.present? && !text.end_with?("\n\n")
            trim(text, links)
            text << (child.name == "li" ? "\n" : "\n\n")
          end
        end
      end
    end

    def trim(text, links)
      text.rstrip!
      links.each { it[:to] = [ it[:to], text.bytesize ].min }
    end

    def shortened(text)
      return text if text.length <= Bluesky::CHARACTER_LIMIT

      cut = text.grapheme_clusters.each_with_object(+"") do |cluster, kept|
        break kept if kept.length + cluster.length >= Bluesky::CHARACTER_LIMIT
        kept << cluster
      end

      "#{cut.sub(/\s+\S*\z/, "").presence || cut}…"
    end

    def attachments
      @attachments ||= post.content.body&.attachments.to_a
    end

    def photo?(attachment)
      attachment.attachable.try(:image?) && attachment.attachable.variable?
    end

    def photos
      @photos ||= attachments.select { photo?(it) }.first(IMAGE_LIMIT).filter_map do |attachment|
        prepared(attachment.attachable, IMAGE_SIZE, :resize_to_limit)&.merge(alt: attachment.node["alt"].to_s)
      end
    end

    def captions
      attachments.filter_map { it.node["caption"].presence }
    end

    def card_image
      image = post.open_graph_image.attached? ? post.open_graph_image.blob : post.first_image
      prepared(image, CARD_IMAGE_SIZE, :resize_to_fill) if image.try(:variable?) && !post.open_graph_image_suppressed?
    end

    def opaque(image)
      image = srgb(image)
      image.has_alpha? ? image.flatten(background: 255) : image
    end

    def srgb(image)
      image.get_typeof("icc-profile-data").zero? ? image.colourspace(:srgb) : image.icc_transform("srgb")
    rescue Vips::Error
      image.colourspace(:srgb)
    end

    def prepared(blob, size, resize)
      blob.open do |file|
        IMAGE_QUALITIES.each do |quality|
          resized = ImageProcessing::Vips.source(file).custom { opaque(it) }.public_send(resize, *size).convert("jpg").saver(quality: quality, strip: true).call
          next if resized.size > Bluesky::IMAGE_LIMIT

          picture = Vips::Image.new_from_file(resized.path)
          return { data: resized.read, content_type: "image/jpeg", width: picture.width, height: picture.height }
        end

        nil
      end
    rescue Vips::Error, ActiveStorage::FileNotFoundError
      nil
    end
end
