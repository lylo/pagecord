module BlogsHelper
  include OpenGraphHelper

  def page_type
    if @post
      "article"
    else
      "website"
    end
  end

  def page_title
    if @post&.home_page?
      blog_title(@post.blog)
    elsif @post
      entry_page_title(@post.title.presence || @post.summary, @post.blog, @post.display_date_in_user_timezone)
    elsif @note
      entry_page_title(@note.summary, @note.blog, @note.created_at)
    elsif @blog
      blog_title(@blog)
    end
  end

  def blog_title(blog)
    return blog.seo_title if blog.seo_title.present?
    return blog.title if blog.custom_title?
    "Posts from @#{blog.subdomain}"
  end

  def meta_description
    if @post
      @post.summary(limit: 160)
    elsif @note
      @note.summary(limit: 160)
    elsif @blog.present?
      blog_description(@blog)
    end
  end

  def canonical_url
    if @post.present? && @post.canonical_url.present?
      @post.canonical_url
    elsif @post.present? && !@post.home_page?
      post_url(@post)
    else
      request.base_url + request.path
    end
  end

  def structured_data
    if @post&.post? && !@post.home_page?
      {
        "@context": "https://schema.org",
        "@type": "BlogPosting",
        headline: @post.title.presence || page_title,
        url: canonical_url,
        datePublished: @post.published_at&.iso8601,
        dateModified: @post.updated_at&.iso8601,
        description: meta_description,
        author: { "@type": "Person", name: @blog.display_name },
        mainEntityOfPage: { "@type": "WebPage", "@id": canonical_url }
      }.compact
    else
      url = @blog.present? ? blog_home_url(@blog) : "https://pagecord.com/"
      {
        "@context": "https://schema.org",
        "@type": "WebSite",
        url: url,
        name: @blog.present? ? @blog.title : "Pagecord",
        description: meta_description,
        publisher: {
          "@type": "Organization",
          name: @blog.present? ? @blog.display_name : "Pagecord",
          url: url
        }
      }
    end
  end

  def content_type_class
    return "index" unless @post

    if @post.home_page?
      "home-page"
    elsif @post.page?
      "page"
    else
      "post"
    end
  end

  def blog_bio(blog)
    bio = auto_link(blog.bio)
    return bio unless blog.external_links_in_new_tab?

    Html::ExternalLinksInNewTab.new(blog).transform(bio).html_safe
  end

  def custom_footer_html(blog)
    sanitize blog.custom_footer_html,
      tags: Blog::CustomFooter::ALLOWED_TAGS,
      attributes: Blog::CustomFooter::ALLOWED_ATTRIBUTES
  end

  private

    def entry_page_title(name, blog, time)
      if name.present?
        "#{name} - #{blog.display_name}"
      else
        "#{blog_title(blog)} - #{time.to_formatted_s(:long)}"
      end
    end

    def blog_description(blog)
      if blog.bio.present?
        strip_tags(blog.bio).truncate(140).strip
      else
        blog_title(blog)
      end
    end
end
