require "test_helper"

class CommunityThemeTest < ActiveSupport::TestCase
  test "every theme saves as a blog's custom CSS" do
    blog = blogs(:joel)

    CommunityTheme.all.each do |theme|
      blog.custom_css = theme.css

      assert blog.valid?, "#{theme.slug}: #{blog.errors.full_messages.to_sentence}"
    end
  end

  test "every theme's extras save as a blog's body code" do
    blog = blogs(:joel)

    CommunityTheme.all.filter_map(&:extras).each do |extras|
      blog.custom_body_html = extras

      assert blog.valid?, blog.errors.full_messages.to_sentence
    end
  end

  test "every theme names a blog layout" do
    CommunityTheme.all.each { assert_includes Blog.layouts.keys, it.layout, it.slug }
  end

  test "no theme's folder shares a name with another asset folder" do
    asset_roots = Rails.application.config.assets.paths.map { Pathname(it) } - [ CommunityTheme::ROOT ]

    CommunityTheme.all.each { |theme| assert asset_roots.none? { it.join(theme.slug).exist? }, theme.slug }
  end

  test "the CSS opens with the author's credit" do
    assert CommunityTheme.find("banjo").css.start_with?(<<~CSS)
      /*
       * Banjo, a Pagecord theme by Olly (https://olly.world)
       * Copyright (c) 2026 Olly. MIT licence: https://pagecord.com/themes/banjo
       */
    CSS
  end
end
