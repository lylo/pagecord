require "test_helper"

class App::AnnualsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:joel)
    @user.update!(features: [ "annual" ])
    @annual = blogs(:joel).annuals.create!(year: 2026, stats: { "posts" => 12, "words" => 4_000, "months" => [ 1, 2, 0, 0, 3, 0, 0, 2, 0, 4, 0, 0 ], "weekday" => 0, "part_of_day" => "morning", "top_post_ids" => [], "pictures" => 0 })
    login_as @user
  end

  test "shows the blog's annual" do
    get app_annual_path(2026)

    assert_response :success
    assert_select "h1", text: "@joel annual"
  end

  test "a blog with no avatar or photos shows its initial" do
    get app_annual_path(2026)

    assert_select ".annual-cover .annual-initial", text: "J"
  end

  test "a blog without a subscription gets no pictures page" do
    @annual.update!(stats: @annual.stats.except("pictures"))

    get app_annual_path(2026)

    assert_select ".annual-page", count: 4
    assert_select ".annual-pictures", count: 0
  end

  test "is hidden without the feature" do
    @user.update!(features: [])

    get app_annual_path(2026)

    assert_redirected_to app_root_path
  end

  test "a year without an annual is not found" do
    get app_annual_path(2025)

    assert_response :not_found
  end

  test "the banner and its stylesheet show until the banner is dismissed" do
    travel_to Date.new(2026, 12, 7)
    get app_posts_path
    assert_select "turbo-frame#annual_banner a[href=?]", app_annual_path(2026)
    assert_select "link[href*=annual-banner]"

    delete app_annual_banner_path(2026), as: :turbo_stream

    assert_response :success
    get app_posts_path
    assert_select "turbo-frame#annual_banner", count: 0
    assert_select "link[href*=annual-banner]", count: 0
  end

  test "Settings links to the annual after the banner is dismissed" do
    delete app_annual_banner_path(2026)
    get app_settings_path

    assert_select "a.annual-card[href=?]", app_annual_path(2026)
  end
end
