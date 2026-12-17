class App::PostsController < App::BaseController
  include Pagy::Method
  include EditorContentSecurityPolicy

  # The editor previews embeds too
  editor_content_security_policy only: %i[ new edit create update ]

  rescue_from Pagy::RangeError, with: :redirect_to_first_page

  def index
    # Shown unless explicitly turned off, so nobody loses tags or likes without
    # asking for it.
    @show_info = cookies.encrypted[:posts_info] != "off"

    posts_query = @blog.posts.kept.published.includes(:post_digests, :shares).order(published_at: :desc)
    drafts_query = @blog.posts.kept.draft.includes(:post_digests).order(Arel.sql("COALESCE(posts.published_at, posts.updated_at) DESC"))

    @tag = params[:tag]
    if @tag.present?
      posts_query = posts_query.tagged_with(@tag)
      drafts_query = drafts_query.tagged_with(@tag)
    end

    @search_term = params[:search]
    if @search_term.present?
      if @search_term.match?(/^".*"$/)  # Starts and ends with quotes
        clean_query = @search_term.gsub(/^"|"$/, "")  # Remove quotes
        posts_query = posts_query.search_exact_phrase(clean_query)
        drafts_query = drafts_query.search_exact_phrase(clean_query)
      else
        posts_query = posts_query.search_by_title_and_content(@search_term)
        drafts_query = drafts_query.search_by_title_and_content(@search_term)
      end
    end

    @pagy, @posts = pagy(posts_query, limit: 25)
    @drafts = drafts_query.load
    @drafts_count = @blog.posts.kept.draft.count
    @posts_count = @blog.posts.kept.published.count
    @tab = params[:tab].presence_in(%w[ published drafts ]) || default_tab
    preload_untitled_content(@tab == "published" ? @posts : @drafts)
  end

  def show
    @post = @blog.posts.kept.find_by!(token: params[:token])
    redirect_to edit_app_post_path(@post) if @post.draft?
  end

  def new
    @post = @blog.posts.build
  end

  def edit
    @post = @blog.posts.kept.find_by!(token: params[:token])
  end

  def create
    @post = @blog.posts.build(post_params)

    return render_stale_form_context unless context_blog_id_matches_current_blog?

    if @post.save
      redirect_to saved_post_path, notice: sharing_notice || "Post was successfully created"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    @post = @blog.posts.kept.find_by!(token: params[:token])

    if @post.update(post_params)
      redirect_to saved_post_path, notice: sharing_notice || "Post was successfully updated"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    post = @blog.posts.find_by!(token: params[:token])
    post.destroy!

    redirect_to app_posts_trash_path, notice: "Post was permanently deleted"
  end

  private

    def saved_post_path
      @post.draft? ? app_posts_path(page: params[:page].presence, tab: "drafts") : app_post_path(@post)
    end

    def sharing_notice
      queued = @post.shares.select(&:previously_new_record?)
      return if queued.empty?

      due = (queued.first.created_at + Post::Shareable::SHARE_DELAY).in_time_zone(Current.user.timezone)
      "Post published. Sharing to #{queued.map { it.social_account.platform.titleize }.to_sentence} at #{due.strftime("%H:%M")}."
    end

    def default_tab
      @posts.empty? && @drafts.any? ? "drafts" : "published"
    end

    def preload_untitled_content(posts)
      untitled = posts.select { |post| post.title.blank? && post.text_summary.blank? }
      ActiveRecord::Associations::Preloader.new(records: untitled, associations: :rich_text_content).call
    end

    def post_params
      status = params.dig(:post, :status) == "draft" ? :draft : :published
      permitted = [ :title, :content, :slug, :published_at, :canonical_url, :link_url, :tags_string, :hidden, :locale ]
      permitted += [ :open_graph_image, :open_graph_image_suppressed ] if Current.user.has_premium_access?
      permitted << :comments_closed if @blog.accepts_comments?
      params.require(:post).permit(*permitted, :status).merge(status: status)
    end

    def redirect_to_first_page
      redirect_to app_posts_path
    end
end
