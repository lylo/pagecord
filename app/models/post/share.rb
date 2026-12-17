class Post::Share < ApplicationRecord
  include RoutingHelper, Rails.application.routes.url_helpers

  self.table_name = "post_shares"

  IMAGE_LIMIT = 4
  IMAGE_SIZE = 2000
  IMAGE_QUALITIES = [ 85, 60, 40 ]

  belongs_to :post
  belongs_to :social_account, class_name: "Blog::SocialAccount"

  scope :delivered, -> { where.not(delivered_at: nil) }
  scope :pending, -> { where(delivered_at: nil, error: nil) }
  scope :failed, -> { where.not(error: nil) }

  def delivered?
    delivered_at?
  end

  def failed?
    error?
  end

  def pending?
    !delivered? && !failed?
  end

  def deliver_later(wait: Post::Shareable::SHARE_DELAY)
    Post::Share::DeliverJob.set(wait: wait).perform_later(self)
  end

  def deliver
    with_lock do
      next if delivered? || !post.shareable?

      update!(url: social_account.client.post(text: text, links: links, images: images, card: card, tags: post.tag_list, language: post.effective_locale), delivered_at: Time.current, error: nil)
    rescue Bluesky::Error => e
      update!(error: e.message)
    end
  end

  def text
    whole? ? whole_post[:text] : (post.title.presence || post.text_summary.to_s).truncate(Bluesky::CHARACTER_LIMIT, separator: /\s/, omission: "…")
  end

  # Byte ranges of the text that link somewhere.
  def links
    whole? ? whole_post[:links] : []
  end

  def images
    return [] unless whole?

    image_attachments.first(IMAGE_LIMIT).filter_map { |attachment| image_for(attachment) }
  end

  def card
    return if whole? && (text.present? || image_attachments.any?)

    { uri: post_url(post), title: post.display_title, description: post.summary(limit: 200), image_url: open_graph_image_url }
  end

  private
    # An untitled post short enough to be shared as it is, with no link back.
    def whole?
      post.title.blank? && whole_post[:text].length <= Bluesky::CHARACTER_LIMIT
    end

    def whole_post
      @whole_post ||= begin
        text, links = +"", []
        fragment = Nokogiri::HTML5.fragment(post.content.body&.to_html.to_s)
        fragment.css("#{ActionText::Attachment.tag_name}, figure, sup[data-footnote-ref]").remove
        append(fragment, text, links)
        text = captions.join("\n\n") if text.blank?

        { text: text.rstrip, links: links }
      end
    end

    def captions
      image_attachments.first(IMAGE_LIMIT).filter_map { |attachment| attachment.node["caption"].presence }
    end

    def append(node, text, links)
      node.children.each do |child|
        if child.text?
          words = child.text.gsub(/\{\{\s*more\s*\}\}/, "").gsub(/\s+/, " ")
          text << (text.empty? || text.end_with?("\n") ? words.lstrip : words)
        elsif child.name == "br"
          text << "\n"
        elsif child.element?
          from = text.bytesize
          append(child, text, links)

          if child.name == "a" && child["href"].to_s.match?(%r{\Ahttps?://}) && text.bytesize > from
            links << { from: from, to: text.bytesize, uri: child["href"] }
          elsif child.description&.block? && text.present? && !text.end_with?("\n\n")
            text.rstrip!
            text << (child.name == "li" ? "\n" : "\n\n")
          end
        end
      end
    end

    def image_attachments
      @image_attachments ||= post.content.body&.attachments.to_a.select { it.attachable.try(:image?) && it.attachable.variable? }
    end

    def image_for(attachment)
      attachment.attachable.open do |file|
        IMAGE_QUALITIES.each do |quality|
          resized = ImageProcessing::Vips.source(file).resize_to_limit(IMAGE_SIZE, IMAGE_SIZE).convert("jpg").saver(quality: quality, strip: true).call
          next if resized.size > Bluesky::IMAGE_LIMIT

          picture = Vips::Image.new_from_file(resized.path)
          return { data: resized.read, content_type: "image/jpeg", alt: attachment.node["alt"].to_s, width: picture.width, height: picture.height }
        end

        nil
      end
    end

    def open_graph_image_url
      page = HTTParty.get(post_url(post), timeout: Bluesky::TIMEOUT)
      Nokogiri::HTML(page.body).at_css('meta[property="og:image"]')&.[]("content") if page.success?
    rescue HTTParty::Error, Timeout::Error, SocketError
      nil
    end
end
