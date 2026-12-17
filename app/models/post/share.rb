class Post::Share < ApplicationRecord
  include RoutingHelper, Rails.application.routes.url_helpers

  self.table_name = "post_shares"

  IMAGE_LIMIT = 4
  IMAGE_SIZE = [ 2000, 2000 ]
  CARD_IMAGE_SIZE = [ 1200, 630 ]
  IMAGE_QUALITIES = [ 85, 60, 40 ]
  STALLED_AFTER = 10.minutes

  belongs_to :post
  belongs_to :social_account, class_name: "Blog::SocialAccount", optional: true

  enum :platform, Blog::SocialAccount.platforms

  before_validation { self.platform ||= social_account&.platform }
  before_create { self.due_at ||= Post::Shareable::SHARE_DELAY.from_now }

  scope :delivered, -> { where.not(delivered_at: nil) }
  scope :undelivered, -> { where(delivered_at: nil) }
  scope :pending, -> { undelivered.where(error: nil, cancelled_at: nil) }
  scope :failed, -> { undelivered.where.not(error: nil) }

  def delivered?
    delivered_at?
  end

  def failed?
    !delivered? && error?
  end

  def cancelled?
    !delivered? && cancelled_at?
  end

  def pending?
    !delivered? && !failed? && !cancelled?
  end

  def stalled?
    pending? && due_at.before?(STALLED_AFTER.ago)
  end

  def deliver_later
    Post::Share::DeliverJob.set(wait_until: due_at).perform_later(self)
  end

  # A share that can't go out when its turn comes is removed, which leaves the post free to be shared later.
  def deliver
    with_lock do
      next unless pending?
      next destroy unless post.shareable? && social_account

      update!(url: post_to_platform, delivered_at: Time.current)
    rescue Bluesky::Unauthorized
      social_account.update_column(:unauthorized_at, Time.current)
      update!(error: "Bluesky no longer accepts this blog's app password. Connect the account again in Settings.")
    rescue Bluesky::Error => e
      update!(error: e.message)
    rescue StandardError => e
      Sentry.capture_exception(e)
      update!(error: "Something went wrong sharing this post. Try again in a few minutes.")
    end
  end

  def expedite
    update!(due_at: Time.current, error: nil, cancelled_at: nil)
    deliver_later
  end

  def cancel
    update!(cancelled_at: Time.current, error: nil) unless delivered?
  end

  def text
    whole? ? whole_post[:text] : shortened(post.title.presence || post.text_summary.to_s)
  end

  # Byte ranges of the text that link somewhere.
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
    def post_to_platform
      client = social_account.client
      url = client.post(key: Bluesky.record_key(created_at, id), text: text, links: links, images: images, card: card,
        tags: post.tag_list, language: post.effective_locale)
      social_account.update_columns(handle: client.handle, unauthorized_at: nil)
      url
    end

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
      image = image.colourspace(:srgb)
      image.has_alpha? ? image.flatten(background: 255) : image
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
