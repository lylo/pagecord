class AddDispatchThemeTemplate < ActiveRecord::Migration[8.2]
  class ThemeTemplate < ActiveRecord::Base
  end

  def up
    ThemeTemplate.where(position: 3..).update_all("position = position + 1")

    ThemeTemplate.create!(
      name: "Dispatch", slug: "dispatch", position: 3,
      description: "A newsletter column: bold sans headlines over serif prose, with a list of posts and thumbnails",
      theme: "custom", font: "serif", width: "wide", layout: 2,
      custom_theme_bg_light: "#ffffff", custom_theme_text_light: "#363737", custom_theme_accent_light: "#ff6719",
      custom_theme_bg_dark: "#1c1c1c", custom_theme_text_dark: "#e6e6e6", custom_theme_accent_dark: "#ff7a33"
    )

    swap_pukka_and_haiku
  end

  def down
    swap_pukka_and_haiku

    ThemeTemplate.where(slug: "dispatch").delete_all
    ThemeTemplate.where(position: 4..).update_all("position = position - 1")
  end

  private
    def swap_pukka_and_haiku
      pukka, haiku = ThemeTemplate.find_by!(slug: "pukka"), ThemeTemplate.find_by!(slug: "haiku")
      pukka_position, haiku_position = pukka.position, haiku.position

      pukka.update!(position: haiku_position)
      haiku.update!(position: pukka_position)
    end
end
