class Blogs::NotesController < Blogs::BaseController
  FEED_SIZE = 30

  rate_limit to: 60, within: 1.minute

  before_action(only: :show) { request.format = :html }
  around_action :set_timezone

  def index
    @notes = @blog.notes.latest_first.limit(FEED_SIZE)

    set_blog_cache_headers
    expires_in 5.minutes, public: true
    fresh_when etag: [ @blog.id, @blog.updated_at ], last_modified: @blog.updated_at, public: true
  end

  def show
    @note = @blog.notes.find_by!(token: params[:token])

    set_blog_cache_headers
    fresh_when etag: [ @note, @blog.updated_at ], last_modified: @blog.updated_at, public: true
  end
end
