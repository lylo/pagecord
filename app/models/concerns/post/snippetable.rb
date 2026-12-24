module Post::Snippetable
  extend ActiveSupport::Concern

  included do
    validate :snippets_exist, if: -> { page? && content.changed? }
  end

  class_methods do
    def by_snippet_name
      candidates = joins(:rich_text_content).includes(:rich_text_content, :blog)
        .where("action_text_rich_texts.body LIKE ?", "%snippet%")

      candidates.order(:title, :id).each_with_object(Hash.new([])) do |page, pages|
        page.snippet_names.each { pages[it] += [ page ] }
      end
    end
  end

  def snippet_names
    return [] unless page? && blog.snippets_enabled? && content.body&.to_html.to_s.include?("snippet")

    DynamicVariable::SnippetTag.names_in(content.to_s)
  end

  def missing_snippet_names
    names = snippet_names
    names.any? ? names - blog.snippets.pluck(:name) : []
  end

  private

    def snippets_exist
      return if (missing = missing_snippet_names).empty?

      if missing.include?("")
        errors.add(:content, "has a snippet tag with no name. Write it as {{ snippet | name: your-snippet }}")
      else
        errors.add(:content, "uses a snippet that doesn't exist: #{missing.to_sentence}")
      end
    end
end
