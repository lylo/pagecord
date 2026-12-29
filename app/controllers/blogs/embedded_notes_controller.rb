class Blogs::EmbeddedNotesController < Blogs::BaseController
  include Pagy::Method

  rate_limit to: 60, within: 1.minute

  rescue_from Pagy::RangeError, with: -> { head :gone }

  before_action { request.format = :html }
  around_action :set_timezone

  def index
    @filters = DynamicVariable::PostListParams.new(blog: @blog, params: params).filter_args.slice(*DynamicVariable::NotesTag::FILTERS)
    @pagy, @notes = pagy(@blog.notes.filtered_for_dynamic_variable(**@filters), page: params[:page], limit: DynamicVariable::NotesTag::PAGE_SIZE)

    set_blog_cache_headers
    render layout: false
  end
end
