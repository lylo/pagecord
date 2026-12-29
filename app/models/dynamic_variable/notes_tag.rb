class DynamicVariable::NotesTag
  PAGE_SIZE = 30

  def initialize(blog:, view:, params_string:)
    @blog = blog
    @view = view
    @limit = DynamicVariable::PostListParams.new(blog: blog, params_string: params_string).limit
  end

  def render
    return "" unless @blog.accepts_notes?

    notes = @blog.notes.latest_first.limit(@limit || PAGE_SIZE + 1).to_a
    has_next = @limit.nil? && notes.size > PAGE_SIZE
    notes = notes.first(PAGE_SIZE) if has_next

    @view.render(partial: "blogs/custom_tags/notes", locals: { notes: notes, next_page: (2 if has_next) })
  end
end
