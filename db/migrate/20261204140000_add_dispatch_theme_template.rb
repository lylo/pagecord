class AddDispatchThemeTemplate < ActiveRecord::Migration[8.2]
  ORDER = %w[folly halcyon dispatch haiku pukka archibald holamundo broadside aurelia cardashian hestia novella minimal-mono mozake]

  class ThemeTemplate < ActiveRecord::Base
  end

  def up
    ThemeTemplate.find_or_create_by!(slug: "dispatch") do |template|
      template.assign_attributes(
        name: "Dispatch",
        description: "A newsletter column: bold sans headlines over serif prose, with a list of posts and thumbnails",
        theme: "custom", font: "serif", width: "wide", layout: 2,
        custom_theme_bg_light: "#ffffff", custom_theme_text_light: "#363737", custom_theme_accent_light: "#ff6719",
        custom_theme_bg_dark: "#1c1c1c", custom_theme_text_dark: "#e6e6e6", custom_theme_accent_dark: "#ff7a33"
      )
    end

    ORDER.each.with_index(1) { |slug, position| ThemeTemplate.where(slug: slug).update_all(position: position) }
  end

  def down
    ThemeTemplate.where(slug: "dispatch").delete_all
  end
end
