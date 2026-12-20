module PostsHelper
  def tag_filter_url(tag)
    if @blog
      # For public blog views
      @blog.posts_list_path(tag: tag)
    else
      # For admin views
      request.path + "?tag=#{tag}"
    end
  end

  # Returns the URL of the navigation item to avoid Brakeman warning
  def navigation_item_url(item)
    item.link_url
  end

  def navigation_item_icon(item)
    if item.icon_svg?
      item.icon_svg.html_safe
    elsif item.icon
      inline_svg_tag item.icon
    end
  end

  def new_tab_link_options
    @blog.external_links_in_new_tab? ? { target: "_blank", rel: "noopener" } : {}
  end

  def navigation_item_link_options(item)
    item.external? ? new_tab_link_options : {}
  end

  def filter_description
    parts = []
    parts << "tagged with <strong>#{h @current_tags.join(", ")}</strong>" if @current_tags.present?
    parts << (params[:title] == "true" ? "with titles" : "without titles") if params[:title].present?
    parts << (params[:link_posts] == "true" ? "that are link posts" : "that aren't link posts") if params[:link_posts].present?
    parts << "in <strong>#{h Post.locale_name(@current_lang)}</strong>" if @current_lang.present?
    safe_join([ "Posts ", parts.join(", ").html_safe ])
  end

  def post_tag_data(post)
    { tags: post.tag_list.join(" ") } if post.tag_list.present?
  end

  def post_thumbnail(post)
    if post.open_graph_image.attached?
      post.open_graph_image
    elsif post.first_image.present?
      post.first_image
    end
  end

  def render_post_content(post)
    content = process_dynamic_variables(post)
    content = Html::StripActionTextAttachments.new.transform(content)
    content = process_blog_links(content, post.blog)
    content = ExcerptBreak.strip(content)
    content = insert_snippets(content, post.blog) if post.is_page?
    content.html_safe
  end

  def render_post_excerpt(post)
    content = Html::StripActionTextAttachments.new.transform(post.excerpt_html)
    content = Html::StripFootnotes.new.transform(content)
    process_blog_links(content, post.blog).html_safe
  end

  def render_digest_post_content(post)
    content = Html::StripActionTextAttachments.new.transform(post.content.to_s)
    content = ExcerptBreak.strip(content)
    Html::EmailMediaPreview.new(post_url(post)).transform(content).html_safe
  end

  def process_dynamic_variables(post)
    return post.content.to_s unless post.is_page?

    processor = DynamicVariableProcessor.new(post: post, view: self)
    processor.process(post.content.to_s)
  rescue StandardError => e
    Rails.logger.error "Dynamic variable processing failed for post #{post.id}: #{e.class}: #{e.message}"
    post.content.to_s
  end

  private

    def insert_snippets(content, blog)
      return content unless content.match?(DynamicVariable::SnippetTag::PLACEHOLDER)

      content_for :head, tag.meta(name: "turbo-visit-control", content: "reload")
      DynamicVariable::SnippetTag.insert(content, blog)
    end

    AUTO_LINKABLE = %r{://|www\.|@}

    def auto_link_text(content)
      doc = Nokogiri::HTML::DocumentFragment.parse(content)

      doc.xpath(".//text()[not(ancestor::a or ancestor::pre or ancestor::code)]").each do |node|
        node.replace(auto_link(node.to_html, sanitize: false)) if node.text.match?(AUTO_LINKABLE)
      end

      doc.to_html
    end

    def process_blog_links(content, blog)
      content = auto_link_text(content)
      content = Html::ExternalLinksInNewTab.new(blog).transform(content) if blog.external_links_in_new_tab?
      content
    end
end
