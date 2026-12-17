class Blogs::PostsController < Blogs::BaseController
  include Pagy::Method, RequestHash, PostsHelper, RoutingHelper

  STREAM_PAGE_SIZE = 15
  TITLE_PAGE_SIZE = 100
  RSS_PAGE_SIZE = STREAM_PAGE_SIZE

  helper_method :filtered?

  rate_limit to: 60, within: 1.minute

  skip_forgery_protection only: :not_found
  rescue_from Pagy::RangeError, with: :redirect_to_last_page

  prepend_before_action :ignore_accept_header, only: [ :index, :show ]
  around_action :set_timezone

  def index
    if request.format.html? && @blog.has_custom_home_page? && !filtered?
      @post = @blog.home_page
      if @post&.published? && !@post.scheduled?
        set_blog_cache_headers
        return if fresh_when etag: [ @post.id, @blog.updated_at ], last_modified: @blog.updated_at, public: true, template: "blogs/posts/show"
        return render :show
      end
    end

    render_posts_list
  end

  # Shows a single post or page by its slug.
  def show
    return render_posts_list if @blog.post_url_format == "prefix" && blog_params[:slug] == @blog.post_url_prefix

    @post = @blog.all_posts
      .kept
      .published
      .released
      .for_blog_render
      .find_by!(slug: blog_params[:slug].downcase)

    return redirect_to blog_home_path(@blog), status: :moved_permanently if @post.home_page?

    # Canonicalise: the same slug is recognised under /:slug, /posts/:slug,
    # /:prefix/:slug and dated paths; only the blog's canonical form renders.
    return redirect_to post_path(@post), status: :moved_permanently unless request.path == post_path(@post)

    return if flash.any? # Don't cache responses with flash — session skip prevents flash clearing

    set_blog_cache_headers
    fresh_when etag: [ @post.id, @blog.updated_at ], last_modified: @blog.updated_at, public: true
  end

  # Handle unmatched routes on blog domains
  def not_found
    raise ActiveRecord::RecordNotFound
  end

  protected

    def render_posts_list
      # When posts live in a folder, the archive lives there too: /notes renders
      # the list (via show) and the old /posts path permanently redirects.
      if @blog.post_url_format == "prefix" && request.path == "/posts"
        return redirect_to request.fullpath.sub("/posts", @blog.posts_list_path), status: :moved_permanently
      end

      @current_tags = params[:tag].split(",").map(&:strip) if params[:tag].present?
      @current_lang = params[:lang].to_s.downcase.split("-").first if params[:lang].present?

      scope = @blog.posts.visible.ordered_by_published
      scope = scope.for_blog_render unless @blog.title_layout? && request.format.html?
      scope = scope.tagged_with_any(@current_tags) if @current_tags
      scope = scope.tagged_without_any(params[:without_tag].split(",").map(&:strip)) if params[:without_tag].present?
      scope = scope.titled(params[:title]) if params[:title].present?
      scope = scope.link_posts(params[:link_posts]) if params[:link_posts].present?
      scope = scope.for_locale(@current_lang, @blog.locale) if @current_lang

      @pagy, @posts = pagy(scope, limit: page_size)

      respond_to do |format|
        format.html do
          return unless set_conditional_get_headers
          render :index
        end
        format.rss {
          return unless set_conditional_get_headers
          expires_in 5.minutes, public: true
          render :index, layout: false
        }
      end
    end

  private

    # Cloudflare caches one response per URL, so the URL alone picks the format.
    def ignore_accept_header
      request.format = :html unless params[:format]
    end

    def filtered?
      params[:tag].present? || params[:title].present? || params[:link_posts].present? || params[:lang].present?
    end

    def redirect_to_last_page(exception)
      redirect_to url_for(page: exception.pagy.last, host: request.host)
    end

    def page_size
      return RSS_PAGE_SIZE if request.format.rss?

      @blog.title_layout? ? TITLE_PAGE_SIZE : STREAM_PAGE_SIZE
    end

    def set_conditional_get_headers
      set_blog_cache_headers

      stale?(
        etag: [ @blog.id, @blog.updated_at, @pagy.page ],
        last_modified: @blog.updated_at,
        public: true
      )
    end
end
