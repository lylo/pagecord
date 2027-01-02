class DynamicVariable::NotesTag
  PAGE_SIZE = 30
  FILTERS = %i[ year sort ].freeze

  def initialize(blog:, view:, params_string:)
    @blog = blog
    @view = view
    list_params = DynamicVariable::PostListParams.new(blog: blog, params_string: params_string)
    @limit = list_params.limit
    @filters = list_params.filter_args.slice(*FILTERS)
  end

  def render
    return "" unless @blog.notes_enabled?

    notes = @blog.notes.filtered_for_dynamic_variable(**@filters).limit(@limit || PAGE_SIZE + 1).to_a
    has_next = @limit.nil? && notes.size > PAGE_SIZE
    notes = notes.first(PAGE_SIZE) if has_next

    @view.render(partial: "blogs/custom_tags/notes", locals: { notes: notes, next_page: (2 if has_next), filters: @filters })
  end
end
