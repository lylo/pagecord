require "test_helper"

class Home::SpotlightControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    Rails.cache.clear
  end

  teardown do
    Rails.cache.clear
  end

  test "defaults to trending tab" do
    get spotlight_path

    assert_response :success
    assert_select "nav[aria-label=Spotlight] a[aria-current=page]", "Trending"
  end

  test "should show trending RSS feed" do
    get spotlight_trending_feed_path

    assert_response :success
    assert_equal "application/rss+xml; charset=utf-8", @response.content_type

    xml = Nokogiri::XML(@response.body)

    assert_equal "Pagecord Spotlight", xml.xpath("//channel/title").text
  end

  test "excludes blogs that aren't spotlit from recent" do
    blog = blogs(:joel)
    blog.exclude_from_spotlight

    get spotlight_path(tab: "recent")

    assert_response :success
    assert_no_match blog.subdomain, response.body
  end

  test "a blog made private after its posts were picked drops out of the feed" do
    blog = blogs(:joel)
    ids = Blog.spotlit_posts.where(blog: blog).pluck(:id)
    assert ids.any?
    Rails.stubs(:cache).returns(ActiveSupport::Cache::MemoryStore.new)
    Rails.cache.write([ "public_spotlight", "recent" ], ids)
    blog.update!(password: "letmein")

    get spotlight_path(tab: "recent", format: :rss)

    assert_response :success
    assert_no_match blog.subdomain, response.body
  end

  test "excludes blogs from recently created users from recent" do
    travel_to Time.zone.parse("2026-04-07 12:00:00") do
      blog = blogs(:joel)
      blog.user.update!(created_at: 6.days.ago)

      get spotlight_path(tab: "recent")

      assert_response :success
      assert_no_match blog.subdomain, response.body
    end
  end

  test "excludes posts published within the last 15 minutes from recent" do
    travel_to Time.zone.parse("2026-04-07 12:00:00") do
      post = posts(:one)
      post.update_column(:published_at, 5.minutes.ago)

      get spotlight_path(tab: "recent")

      assert_response :success
      assert_no_match post.slug, response.body
    end
  end

  test "excludes posts published within the last 15 minutes from trending" do
    travel_to Time.zone.parse("2026-04-07 12:00:00") do
      post = posts(:three)
      post.update_columns(published_at: 5.minutes.ago, upvotes_count: 25)
      PageView.create!(blog: post.blog, post: post, viewed_at: 5.minutes.ago, is_unique: true, visitor_hash: "fresh-post")

      get spotlight_path

      assert_response :success
      assert_no_match post.slug, response.body
    end
  end

  test "uses display_title for titleless posts" do
    post = posts(:one)
    post.update_columns(title: nil, text_summary: "Title from summary" + " lorem ipsum" * 30)

    get spotlight_path(tab: "recent")

    assert_response :success
    assert_match "Title from summary", response.body
  end
end
