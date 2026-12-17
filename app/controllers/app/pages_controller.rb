class App::PagesController < App::BaseController
  include EditorContentSecurityPolicy

  # The editor previews embeds, which are third-party iframes
  editor_content_security_policy only: %i[ new edit create update ]

  def index
    @sort = cookies.encrypted[:pages_sort] == "updated" ? "updated" : "alpha"
    @search_term = params[:search].presence
    @pages = matching(@blog.pages.kept.published.order(pages_order))
    @drafts = matching(@blog.pages.kept.draft.order(:title))
    @tab = params[:tab].presence_in(%w[ published drafts ]) || default_tab
  end

  def show
    @page = @blog.pages.kept.find_by!(token: params[:token])
    redirect_to edit_app_page_path(@page) if @page.draft?
  end

  def new
    @page = @blog.pages.build
  end

  def create
    @page = @blog.pages.build(page_params)

    return render_stale_form_context unless context_blog_id_matches_current_blog?

    if @page.save
      redirect_to saved_page_path, notice: "Page was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @page = @blog.pages.kept.find_by!(token: params[:token])
  end

  def update
    @page = @blog.pages.kept.find_by!(token: params[:token])

    if @page.update(page_params)
      redirect_to saved_page_path, notice: "Page was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @page = @blog.pages.find_by!(token: params[:token])
    @blog.update!(home_page_id: nil) if @page.home_page?
    @page.destroy!
    redirect_to app_pages_trash_path, notice: "Page was permanently deleted."
  end

  private

    def saved_page_path
      @page.draft? ? app_pages_path(tab: "drafts") : app_page_path(@page)
    end

    def matching(pages)
      @search_term ? pages.search_by_title_and_content(@search_term) : pages
    end

    def default_tab
      @pages.empty? && @drafts.any? ? "drafts" : "published"
    end

    def pages_order
      @sort == "updated" ? Arel.sql("updated_at DESC, LOWER(title)") : Arel.sql("CASE WHEN id = #{@blog.home_page_id.to_i} THEN 0 ELSE 1 END, LOWER(title), updated_at DESC")
    end

    def page_params
      status = params.dig(:post, :status) == "draft" ? :draft : :published
      permitted = [ :title, :content, :slug, :hidden ]
      permitted += [ :open_graph_image, :open_graph_image_suppressed ] if Current.user.has_premium_access?
      params.require(:post).permit(*permitted, :status).merge(is_page: true, status: status)
    end
end
