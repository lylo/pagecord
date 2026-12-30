module OpenGraphHelper
  def has_open_graph_image?
    open_graph_image.present?
  end

  def open_graph_image
    return dynamic_og_image_for_post(@post) if @post&.open_graph_image_suppressed?
    if @post&.open_graph_image&.attached?
      resized_image_url @post.open_graph_image, width: 1200, height: 630, crop: true
    elsif @post&.first_image.present?
      resized_image_url @post.first_image, width: 1200, height: 630, crop: true
    elsif @post
      dynamic_og_image_for_post(@post)
    elsif @note
      dynamic_og_image_for_note(@note)
    elsif @blog
      dynamic_og_image_for_blog(@blog)
    end
  end

  def open_graph_image_alt
    return if @post.nil? || @post.open_graph_image_suppressed? || @post.open_graph_image&.attached?

    @post.first_image_alt
  end

  private

    def dynamic_og_image_for_post(post)
      build_dynamic_og_url(
        title: post.display_title == post.summary ? post.summary(limit: 140) : post.display_title,
        subtitle: post.blog.display_name,
        blog: post.blog,
        locale: post.effective_locale
      )
    end

    def dynamic_og_image_for_note(note)
      build_dynamic_og_url(
        title: note.summary(limit: Note::MAX_LENGTH).presence || note.display_title,
        subtitle: note.blog.display_name,
        blog: note.blog,
        locale: note.blog.locale
      )
    end

    def dynamic_og_image_for_blog(blog)
      build_dynamic_og_url(
        title: blog.display_name,
        subtitle: blog_domain(blog),
        blog: blog,
        locale: blog.locale
      )
    end

    def build_dynamic_og_url(title:, subtitle:, blog:, locale:)
      worker_url = ENV["OG_WORKER_URL"]
      return nil unless worker_url.present?

      params = {
        title: title,
        blogTitle: subtitle,
        lang: locale
      }

      params[:avatar] = if blog.avatar.attached?
        # Use the :thumb variant to avoid cdn-cgi proxy issues
        rails_public_blob_url(blog.avatar.variant(:thumb))
      else
        if Rails.env.production?
          "https://pagecord.com/pagecord-mark-96.png"
        else
          "#{request.protocol}#{request.host_with_port}/pagecord-mark-96.png"
        end
      end

      colors = blog.og_theme_colors
      params[:bgColor] = colors[:bg]
      params[:textColor] = colors[:text]
      params[:accentColor] = colors[:accent]
      params[:font] = blog.font

      if (signing_secret = ENV["OG_SIGNING_SECRET"]).present?
        params[:signature] = generate_og_signature(params, signing_secret)
      end

      "#{worker_url}?#{params.to_query}"
  end

    def blog_domain(blog)
      blog.host
    end

    def generate_og_signature(params, secret)
      OpenSSL::HMAC.hexdigest("SHA256", secret, JSON.generate(params.sort))
    end
end
