class DynamicVariable::PhotosTag < DynamicVariable::PostsTag
  def initialize(blog:, view:, params_string:)
    super
    @style = "photos"
  end
end
