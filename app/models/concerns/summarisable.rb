module Summarisable
  extend ActiveSupport::Concern

  def summary(limit: 64)
    text_summary.to_s.truncate(limit, separator: /\s/)
  end

  def has_text_content?
    text_summary.present?
  end

  private

    def without_links(text)
      text.gsub(%r{https?://\S+}, "")
    end
end
