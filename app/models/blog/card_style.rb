# The colours and font a share card needs to look like the blog, read from its
# design's stylesheet and custom CSS on top of its appearance settings
class Blog::CardStyle
  PAGE = /\A(?::root|html|\.blog|body|(?:html |body)?\[data-theme[^\]]*\])\z/
  TITLE = /\A(?:\*|(?:(?:body|article|\.blog|\.h-entry)[^\s>]*[\s>]+)*(?:h1|(?:h1)?\.post-title))\z/
  THEME_VARIABLES = /\A--(?:theme-|color-|font-body\z)/
  UNSET = %w[ inherit initial unset revert transparent none ].freeze
  IMPORTED_FAMILY = /[?&|]family=([^"')&;]+)/
  MINIMUM_CONTRAST = 2
  MAX_VALUE_LENGTH = 2000
  FUNCTION_ARGUMENTS = /\((?:[^()]|\g<0>)*\)/

  attr_reader :blog

  def initialize(blog)
    @blog = blog
  end

  def to_h
    return settings if css.blank?

    Rails.cache.fetch([ "card_style", Digest::SHA256.hexdigest([ css, settings, blog.theme ].to_json) ], expires_in: 1.day) do
      { **colors, font: generic_font, font_family: imported_font }
    end
  end

  private

    def settings
      { **blog.og_theme_colors, font: blog.font.presence || "sans", font_family: nil }
    end

    def css
      @css ||= [ design_css, blog.custom_css ].compact_blank.join("\n")
    end

    def design_css
      template, version = blog.theme_template, blog.theme_template_version
      template.css(version) if template&.stylesheet?(version)
    end

    def colors
      colors = {
        bg: hex(last_layer(page_value("background", "background-color") || "var(--color-bg)")),
        text: hex(page_value("color") || "var(--color-text)"),
        accent: hex("var(--color-accent)")
      }

      readable?(**colors) ? colors : settings.slice(:bg, :text, :accent)
    end

    def readable?(bg:, text:, accent:)
      bg && text && accent && [ text, accent ].all? { contrast(bg, it) >= MINIMUM_CONTRAST }
    end

    def contrast(*colors)
      darker, lighter = colors.map { luminance(it) }.sort
      (lighter + 0.05) / (darker + 0.05)
    end

    def luminance(color)
      red, green, blue = color.scan(/\h\h/).map do
        channel = it.hex / 255.0
        channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4
      end

      0.2126 * red + 0.7152 * green + 0.0722 * blue
    end

    def hex(value)
      case resolve(value)
      when /\A#\h{6}\z/ then $&.downcase
      when /\A#\h{3}\z/ then $&.downcase.gsub(/\h/) { it * 2 }
      end
    end

    # Images and gradients can sit over a background colour, which comes in the last layer
    def last_layer(background)
      resolve(background).gsub(FUNCTION_ARGUMENTS, "").split(",").last.to_s[/#\h+/].to_s
    end

    def generic_font
      case font_stack.scan(/monospace|sans-serif|system-ui|serif/).last
      when "monospace" then "mono"
      when "sans-serif", "system-ui" then "sans"
      when "serif" then "serif"
      else settings[:font]
      end
    end

    # The first choice in the font stack, if the CSS imports it
    def imported_font
      words = font_stack.gsub(FUNCTION_ARGUMENTS, "").split(",").first.to_s.delete(%q("')).split

      imported_families.each do |family|
        name = words.last(family.split("-").size).join(" ")
        return name if name.parameterize == family
      end
      nil
    end

    def imported_families
      css.scan(/@import[^;]+/).flat_map { it.scan(IMPORTED_FAMILY).flatten }.flat_map { it.split("|") }
        .map { CGI.unescape(it).split(":").first.to_s.parameterize }.compact_blank
    end

    def font_stack
      @font_stack ||= resolve(value_of(TITLE, "font", "font-family") || page_value("font", "font-family", "--font-body") || "var(--font-#{settings[:font]})")
    end

    def page_value(*properties)
      value_of(PAGE, *properties)
    end

    def value_of(selector, *properties)
      declarations.reverse.find { |selectors, name, value| name.in?(properties) && UNSET.exclude?(value) && selectors.any?(selector) }&.last
    end

    def resolve(value)
      5.times do
        return "" if value.length > MAX_VALUE_LENGTH
        value = value.gsub(/var\(\s*(--[\w-]+)\s*(?:,([^()]*))?\)/) { variables[$1] || $2.to_s }
      end
      value.length > MAX_VALUE_LENGTH ? "" : value.strip
    end

    def variables
      @variables ||= default_variables.merge(declarations.filter_map { |selectors, name, value| [ name, value ] if name.start_with?("--") && selectors.any?(PAGE) }.to_h)
    end

    def default_variables
      {
        "--theme-bg" => settings[:bg], "--theme-text" => settings[:text], "--theme-accent" => settings[:accent],
        "--color-bg" => "var(--theme-bg)", "--color-text" => "var(--theme-text)", "--color-accent" => "var(--theme-accent)",
        "--font-sans" => "sans-serif", "--font-serif" => "serif", "--font-mono" => "monospace"
      }
    end

    # Each [selectors, property, value] outside a media query, in order
    def declarations
      @declarations ||= Crass.parse(css).select { it[:node] == :style_rule }.flat_map do |rule|
        selectors = rule[:selector][:value].split(",").map(&:strip).select { applies?(it) }
        themed = selectors.any? { it.include?("[data-theme") }

        rule[:children].select { it[:node] == :property }.filter_map do |property|
          # Pagecord sets the theme's variables on [data-theme], so a value on :root or body never shows
          [ selectors, property[:name], property[:value].encode("UTF-8") ] if themed || !property[:name].match?(THEME_VARIABLES)
        end
      end
    end

    def applies?(selector)
      theme = selector[/\[data-theme=["']?(\w+)/, 1]
      theme.nil? || theme == blog.theme
    end
end
