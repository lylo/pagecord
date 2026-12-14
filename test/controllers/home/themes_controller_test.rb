require "test_helper"

class Home::ThemesControllerTest < ActionDispatch::IntegrationTest
  test "index lists every theme" do
    get themes_path

    assert_response :success
    CommunityTheme.all.each { assert_select "h2", it.name }
  end

  test "show gives the layout to choose and the CSS to copy" do
    get theme_path("arcade")

    assert_response :success
    assert_select "h1", "Arcade"
    assert_select "h3", "1. Choose the Cards layout at Standard width"
    assert_select "code", text: /Arcade, a Pagecord theme/
  end

  test "an unknown theme is not found" do
    get theme_path("missing")

    assert_response :not_found
  end
end
