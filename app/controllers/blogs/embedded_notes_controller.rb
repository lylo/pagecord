class Blogs::EmbeddedNotesController < Blogs::BaseController
  include Pagy::Method

  rate_limit to: 60, within: 1.minute

  rescue_from Pagy::RangeError, with: -> { head :gone }

  before_action { request.format = :html }
  around_action :set_timezone

  def index
    @pagy, @notes = pagy(@blog.notes.latest_first, page: params[:page], limit: DynamicVariable::NotesTag::PAGE_SIZE)

    set_blog_cache_headers
    render layout: false
  end
end
