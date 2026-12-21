require "test_helper"

class Blog::CardStyleTest < ActiveSupport::TestCase
  setup do
    @blog = blogs(:joel)
  end

  test "uses the appearance settings without any CSS" do
    @blog.font = "serif"

    assert_equal({ bg: "#ffffff", text: "#334155", accent: "#4fbd9c", font: "serif" }, style)
  end

  test "reads the theme's colour variables, ignoring dark mode" do
    @blog.custom_css = <<~CSS
      :root { --paper: #FBF; }
      [data-theme] { --theme-bg: var(--paper); --theme-text: #111111; --theme-accent: #990000; }
      @media (prefers-color-scheme: dark) { [data-theme] { --theme-bg: #000000; } }
    CSS

    assert_equal({ bg: "#ffbbff", text: "#111111", accent: "#990000" }, style.slice(:bg, :text, :accent))
  end

  test "keeps the appearance colours unless all three can be read" do
    @blog.custom_css = "[data-theme] { --theme-bg: #000000; --theme-text: oklch(90% 0 0); }"

    assert_equal({ bg: "#ffffff", text: "#334155", accent: "#4fbd9c" }, style.slice(:bg, :text, :accent))
  end

  test "ignores theme variables that never show on the blog" do
    @blog.custom_css = ':root { --theme-bg: #ff0000; } [data-theme="mint"] { --theme-bg: #00ff00; }'

    assert_equal "#ffffff", style[:bg]
  end

  test "reads the kind of font through variables and shorthand" do
    @blog.custom_css = <<~CSS
      :root { --reading: "Source Serif 4", Georgia, serif; }
      body { font: 400 clamp(1rem, 2vw, 2rem)/1.5 var(--reading); }
    CSS

    assert_equal "serif", style[:font]
  end

  test "prefers the post title's font" do
    @blog.custom_css = <<~CSS
      h1.post-title, .blog-title { font-family: Fraunces, serif; }
      .post-body h1 { font-family: monospace; }
      body { font-family: Outfit, sans-serif; }
    CSS

    assert_equal "serif", style[:font]
  end

  test "prefers the font on .blog to the one on the body" do
    @blog.custom_css = ".blog { font-family: Georgia, serif; } body { font-family: monospace; }"

    assert_equal "serif", style[:font]
  end

  test "reads the design's stylesheet beneath the custom CSS" do
    @blog.assign_design(theme_templates(:aurelia))
    assert_equal "serif", style[:font]

    @blog.custom_css = ".post-title { font-family: monospace; }"
    assert_equal "mono", style[:font]
  end

  test "gives up on variables that refer to themselves" do
    @blog.custom_css = "[data-theme] { --theme-bg: #{"var(--theme-bg) " * 50}; }"

    assert_equal "#ffffff", style[:bg]
  end

  private

    def style
      Blog::CardStyle.new(@blog).to_h
    end
end
