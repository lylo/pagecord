# The colours and font a share card needs to look like the blog, read from its
# design's stylesheet and custom CSS on top of its appearance settings
class Blog::CardStyle
  THEMED = /\A(?:body)?\[data-theme[^\]]*\]\z/
  BODY = /\Abody\z|#{THEMED}/
  ROOT = /\A(?::root|html)\z|#{BODY}/
  TITLE = /\A(?:\.blog )?(?:h1|(?:h1)?\.post-title)\z/

  # Variables Pagecord declares on the body, which only a [data-theme] rule overrides
  THEME_VARIABLE = /\A--(?:theme-|font-body\z)/
  MAX_VALUE_LENGTH = 2000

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
      @settings ||= { **blog.og_theme_colors, font: blog.font.presence || "sans", font_family: nil }
    end

    def css
      @css ||= [ design_css, blog.custom_css ].compact_blank.join("\n")
    end

    def design_css
      template, version = blog.theme_template, blog.theme_template_version
      template.css(version) if template&.stylesheet?(version)
    end

    def colors
      colors = %i[ bg text accent ].index_with { hex(variables["--theme-#{it}"]) }
      colors.values.all? ? colors : settings.slice(:bg, :text, :accent)
    end

    def hex(value)
      color = resolve(value).downcase
      color = color.gsub(/\h/) { it * 2 } if color.match?(/\A#\h{3}\z/)
      color if color.match?(/\A#\h{6}\z/)
    end

    def generic_font
      case font_stack.scan(/monospace|sans-serif|system-ui|serif/).last
      when "monospace" then "mono"
      when "sans-serif", "system-ui" then "sans"
      when "serif" then "serif"
      else settings[:font]
      end
    end

    def imported_font
      imported_families.select { font_stack.include?(it) }.max_by(&:length)
    end

    def imported_families
      css.scan(/@import[^;]+/).flat_map { it.scan(/family=([^&"')]+)/).flatten }
        .flat_map { CGI.unescape(it).split("|") }.map { it.split(":").first.to_s.strip }.compact_blank
    end

    def font_stack
      @font_stack ||= resolve(font_on(TITLE) || font_on(".blog") || font_on(BODY) || "var(--font-body)")
    end

    def font_on(selector)
      declarations.reverse.find { |selectors, name, value| name.in?(%w[ font font-family ]) && value != "inherit" && selectors.any?(selector) }&.last
    end

    def resolve(value)
      5.times { value = value.gsub(/var\(\s*(--[\w-]+)\s*(?:,([^()]*))?\)/) { variables[$1] || $2.to_s } if value.length <= MAX_VALUE_LENGTH }
      value.length <= MAX_VALUE_LENGTH ? value.strip : ""
    end

    def variables
      @variables ||= default_variables.merge(declarations.filter_map { |selectors, name, value|
        [ name, value ] if name.start_with?("--") && selectors.any?(name.match?(THEME_VARIABLE) ? THEMED : ROOT)
      }.to_h)
    end

    # As blog-themes.css, the font classes in blogs.css and the blog layout declare them
    def default_variables
      {
        "--theme-bg" => settings[:bg], "--theme-text" => settings[:text], "--theme-accent" => settings[:accent],
        "--font-sans" => "sans-serif", "--font-serif" => "serif", "--font-mono" => "monospace",
        "--font-body" => "var(--font-#{settings[:font]})"
      }
    end

    # Each [selectors, property, value] outside a media query, in order
    def declarations
      @declarations ||= Crass.parse(css).select { it[:node] == :style_rule }.flat_map do |rule|
        selectors = rule[:selector][:value].split(",").map(&:strip).select { for_this_theme?(it) }
        rule[:children].select { it[:node] == :property }.map { [ selectors, it[:name], it[:value].encode("UTF-8") ] }
      end
    end

    def for_this_theme?(selector)
      theme = selector[/\[data-theme=["']?(\w+)/, 1]
      theme.nil? || theme == blog.theme
    end
end
