class App::Posts::LinksController < App::BaseController
  layout false

  def index
    @posts = @blog.all_posts.kept.published.released.where.not(id: @blog.home_page_id).order(published_at: :desc).limit(8)
    @posts = @posts.search_by_title_and_content(params[:search]) if params[:search].present?
  end
end
