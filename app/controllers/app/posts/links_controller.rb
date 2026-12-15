class App::Posts::LinksController < App::BaseController
  MAX_RESULTS = 8

  layout false

  def index
    @search_term = params[:search].to_s.strip
    @posts = matching_posts.limit(MAX_RESULTS)
  end

  private

    def matching_posts
      return linkable_posts.order(published_at: :desc) if @search_term.blank?

      linkable_posts.search_by_title_and_content(@search_term).reorder(title_matches_first, published_at: :desc)
    end

    def linkable_posts
      @blog.all_posts.kept.published.released.where.not(id: @blog.home_page_id)
    end

    def title_matches_first
      Arel.sql("COALESCE(posts.title, '') ILIKE ? DESC", "%#{Post.sanitize_sql_like(@search_term)}%")
    end
end
