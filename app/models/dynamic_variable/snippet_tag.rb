# Renders a placeholder, which .insert swaps for the snippet once the page's
# HTML has been through every transformation that would rewrite a script.
class DynamicVariable::SnippetTag
  include DynamicVariable::Params

  PLACEHOLDER = %r{(<p>\s*)?<span data-snippet="([a-z0-9-]*)"></span>(?(1)\s*</p>)}

  def self.insert(content, blog)
    names = content.scan(PLACEHOLDER).map(&:last)
    snippets = blog.custom_code_active? ? blog.snippets.where(name: names).pluck(:name, :html).to_h : {}
    content.gsub(PLACEHOLDER) { snippets[$2] }
  end

  def self.names_in(content)
    tags = content.gsub(DynamicVariableProcessor::CODE_BLOCK, "").scan(DynamicVariableProcessor::TAG)
    tags.filter_map { |tag, params_string| new(params_string: params_string).name if tag == "snippet" }.uniq
  end

  def initialize(params_string:, blog: nil, **)
    @params_string = params_string
    @blog = blog
  end

  def name
    parse_params(@params_string.gsub("&nbsp;", " "))[:name].to_s.delete("“”‘’").downcase
  end

  def render
    return "{{ #{"snippet #{@params_string}".strip} }}" unless @blog.snippets_enabled?

    %(<span data-snippet="#{name if name.match?(Blog::Snippet::NAME_FORMAT)}"></span>)
  end
end
