class CommunityTheme < Data.define(:slug, :name, :author, :author_url, :added_on, :description, :layout, :colours)
  ROOT = Rails.root.join("community_themes")

  def self.all
    ROOT.glob("*/theme.yml").map do |path|
      new(slug: path.dirname.basename.to_s, **YAML.load_file(path, permitted_classes: [ Date ]).symbolize_keys)
    end.sort_by { [ -it.added_on.jd, it.name ] }
  end

  def self.find(slug)
    all.find { it.slug == slug } || raise(ActiveRecord::RecordNotFound)
  end

  def to_param
    slug
  end

  def css
    <<~CSS + ROOT.join(slug, "theme.css").read
      /*
       * #{name}, a Pagecord theme by #{author} (#{author_url})
       * Copyright (c) #{added_on.year} #{author}. MIT licence: https://pagecord.com/themes/#{slug}
       */

    CSS
  end

  def extras
    ROOT.join(slug, "body.html").then { it.read if it.exist? }
  end

  def layout_name
    layout.delete_suffix("_layout").capitalize
  end

  def screenshot
    "#{slug}/screenshot.webp"
  end

  def band_style
    colours.map { |name, colour| "--band-#{name}: #{colour}" }.join("; ")
  end
end
