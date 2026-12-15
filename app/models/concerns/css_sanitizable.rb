module CssSanitizable
  extend ActiveSupport::Concern

  # NOTE: The custom_css attribute is NOT mutated during validation.
  # Instead, validation checks if the CSS would be modified by sanitization.
  # If it would be modified, validation fails and the original CSS is preserved
  # in the textarea so the user can fix it without losing their work.

  included do
    validate :custom_css_safety, if: -> { custom_css.present? }
  end

  def sanitized_custom_css
    # Returns sanitized CSS safe for rendering in <style> tags
    # Sanitization happens in before_validation callback
    custom_css&.html_safe
  end

  private

    def custom_css_safety
      return unless custom_css.present?

      # Check size limit first for a clearer error message
      max_size = Css::Sanitizer::MAX_CSS_SIZE
      if custom_css.bytesize > max_size
        errors.add(:custom_css, "Custom CSS can be up to #{max_size / 1024}KB.")
        return
      end

      # Use custom CSS sanitizer that handles XSS prevention,
      # @import whitelisting for Google Fonts, and CSS custom properties
      sanitized = Css::Sanitizer.sanitize_stylesheet(custom_css)

      # Normalize for comparison (browsers may send \r\n, Crass rewrites @layer foo; as @layer foo{})
      original_normalized = normalize_css_for_comparison(custom_css)
      sanitized_normalized = normalize_css_for_comparison(sanitized)

      # If sanitization changed the CSS, something unsafe or unsupported was removed
      # Don't mutate the attribute - let the user see what failed and fix it
      if original_normalized != sanitized_normalized
        problems = Css::Sanitizer.problems(custom_css).presence || [ "Something in this CSS isn't supported or isn't safe." ]
        problems.each { errors.add(:custom_css, it) }
      end
    end

    def normalize_css_for_comparison(css)
      css.gsub("\r\n", "\n")
         .gsub(/@layer\s+([^{;]+);/, '@layer \1{}') # Crass rewrites bare @layer declarations
         .gsub("/**/", "") # Sanitize separates some tokens with an empty comment, such as 4n/**/+2
         .strip
    end
end
