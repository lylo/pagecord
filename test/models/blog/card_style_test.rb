require "test_helper"

class Blog::CardStyleTest < ActiveSupport::TestCase
  setup do
    @blog = blogs(:joel)
  end

  test "uses the appearance settings without any CSS" do
    @blog.font = "serif"

    assert_equal({ bg: "#ffffff", text: "#334155", accent: "#4fbd9c", font: "serif", font_family: nil }, style)
  end

  test "reads the theme's colour variables, ignoring dark mode" do
    @blog.custom_css = <<~CSS
      :root { --paper: #FBF; }
      [data-theme] { --theme-bg: var(--paper); --theme-text: #111111; --theme-accent: #990000; }
      @media (prefers-color-scheme: dark) { [data-theme] { --theme-bg: #000000; } }
    CSS

    assert_equal({ bg: "#ffbbff", text: "#111111", accent: "#990000" }, style.slice(:bg, :text, :accent))
  end

  test "reads colours set on the body" do
    @blog.custom_css = "body { background: #101010 !important; color: #eeeeee; } .blog { background: transparent; }"

    assert_equal({ bg: "#101010", text: "#eeeeee", accent: "#4fbd9c" }, style.slice(:bg, :text, :accent))
  end

  test "reads the background colour beneath images and gradients" do
    @blog.custom_css = "body { background: radial-gradient(ellipse, rgba(0, 0, 0, 0.1), transparent 60%), url(paper.png) #eef2ec; }"

    assert_equal "#eef2ec", style[:bg]
  end

  test "ignores theme variables that never show on the blog" do
    @blog.custom_css = ':root { --theme-bg: #ff0000; } [data-theme="mint"] { --theme-bg: #00ff00; }'

    assert_equal "#ffffff", style[:bg]
  end

  test "keeps the appearance colours when the CSS ones can't be read together" do
    @blog.custom_css = "body { background: linear-gradient(#000, #333); color: #fff; }"
    assert_equal({ bg: "#ffffff", text: "#334155", accent: "#4fbd9c" }, style.slice(:bg, :text, :accent))

    @blog.custom_css = "body { color: #fefefe; }"
    assert_equal "#334155", style[:text]
  end

  test "names an imported font" do
    @blog.custom_css = <<~CSS
      @import url("https://fonts.googleapis.com/css2?family=Source+Serif+4:opsz,wght@8..60,400&family=Lato&display=swap");
      :root { --reading: "Source Serif 4", Georgia, serif; }
      body { font: 400 clamp(1rem, 2vw, 2rem)/1.5 var(--reading); }
    CSS

    assert_equal({ font: "serif", font_family: "Source Serif 4" }, style.slice(:font, :font_family))
  end

  test "names a font imported from Bunny Fonts by its slug" do
    @blog.custom_css = "@import url(https://fonts.bunny.net/css?family=lato:400|space-grotesk:400,700); body { font-family: 'Space Grotesk', sans-serif; }"

    assert_equal "Space Grotesk", style[:font_family]
  end

  test "ignores a malformed font import" do
    @blog.custom_css = '@import url("https://fonts.googleapis.com/css2?family=%zz%"); body { font-family: Lato, serif; }'

    assert_equal({ font: "serif", font_family: nil }, style.slice(:font, :font_family))
  end

  test "prefers the post title's font" do
    @blog.custom_css = <<~CSS
      @import url("https://fonts.googleapis.com/css2?family=Fraunces&family=Outfit");
      h1.post-title, .blog-title { font-family: Fraunces, serif; }
      .post-body h1 { font-family: monospace; }
      body { font-family: Outfit, sans-serif; }
    CSS

    assert_equal({ font: "serif", font_family: "Fraunces" }, style.slice(:font, :font_family))
  end

  test "uses the kind of font when it isn't imported" do
    @blog.font = "serif"
    @blog.custom_css = ".blog { font: 14px/1.6 system-ui, sans-serif; }"

    assert_equal({ font: "sans", font_family: nil }, style.slice(:font, :font_family))
  end

  test "reads the design's stylesheet beneath the custom CSS" do
    @blog.apply_design(theme_templates(:broadside))
    assert_equal "Space Grotesk", style[:font_family]

    @blog.custom_css = "body { font-family: monospace; }"
    assert_equal({ font: "mono", font_family: nil }, style.slice(:font, :font_family))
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
