require "test_helper"

class Blogs::RobotsControllerTest < ActionDispatch::IntegrationTest
  include RoutingHelper

  setup do
    @blog = blogs(:joel)
    host! "#{@blog.subdomain}.#{Rails.application.config.x.domain}"
  end

  test "should get robots.txt for regular domain" do
    get blog_robots_path

    assert_response :success
    assert_equal "text/plain; charset=utf-8", @response.content_type
    assert_includes @response.body, "Blog robots.txt for #{@blog.subdomain}"
    assert_includes @response.body, "Allow: /"
    assert_includes @response.body, "Sitemap:"
    assert_includes @response.body, "Disallow: /posts/*/upvotes"
    assert_includes @response.body, "Disallow: /posts/*/comments"
    assert_includes @response.body, "Disallow: /posts/*/replies"
    assert_includes @response.body, "Disallow: /upvotes/"
    assert_includes @response.body, "User-agent: GPTBot"
    refute_includes @response.body, "User-agent: OAI-SearchBot"
    refute_includes @response.body, "User-agent: ChatGPT-User"
  end

  test "should get robots.txt for custom domain" do
    blog = blogs(:annie)
    get "/robots.txt", headers: { "Host" => blog.custom_domain }

    assert_response :success
    assert_equal "text/plain; charset=utf-8", @response.content_type
    assert_includes @response.body, "Blog robots.txt for #{blog.subdomain}"
    assert_includes @response.body, "Allow: /"
    assert_includes @response.body, "Sitemap:"
    assert_includes @response.body, "User-agent: GPTBot"
  end

  test "should disallow all indexing" do
    @blog.update!(allow_search_indexing: false)

    get blog_robots_path

    assert_response :success
    assert_equal "text/plain; charset=utf-8", @response.content_type
    assert_equal "User-agent: *\nDisallow: /\n", @response.body
  end

  test "should let crawlers into an unreviewed blog so they see its noindex" do
    blog = blogs(:vivian)
    blog.update!(reviewed_at: nil)
    host! "#{blog.subdomain}.#{Rails.application.config.x.domain}"

    get blog_robots_path

    assert_not blog.search_indexable?
    assert_includes @response.body, "Blog robots.txt for #{blog.subdomain}"
    assert_not_includes @response.body, "User-agent: *\nDisallow: /\n"
  end

  test "should serve custom crawler rules alongside the default section for subscriber" do
    @blog.update!(custom_robots_txt: "User-agent: Bubbles\nDisallow: /archive\n")

    get blog_robots_path

    assert_response :success
    assert_equal "text/plain; charset=utf-8", @response.content_type
    assert_includes @response.body, "Blog robots.txt for #{@blog.subdomain}"
    assert_includes @response.body, "Allow: /"
    assert_includes @response.body, "Disallow: /posts/*/upvotes"
    assert_includes @response.body, "Disallow: /posts/*/comments"
    assert_includes @response.body, "Disallow: /posts/*/replies"
    assert_includes @response.body, "Disallow: /upvotes/"
    assert_includes @response.body, "Sitemap:"
    assert_includes @response.body, "User-agent: Bubbles"
    refute_includes @response.body, "User-agent: GPTBot"
  end

  test "should ignore custom crawler rules when search indexing is disabled" do
    @blog.update!(allow_search_indexing: false, custom_robots_txt: "User-agent: Bubbles\nDisallow: /archive\n")

    get blog_robots_path

    assert_response :success
    assert_equal "User-agent: *\nDisallow: /\n", @response.body
  end

  test "should keep serving custom robots txt for a lapsed subscriber" do
    @user = users(:joel)
    @user.subscription.update!(next_billed_at: 1.day.ago)
    @blog.update!(custom_robots_txt: "User-agent: Bubbles\nAllow: /\n")

    get blog_robots_path

    assert_response :success
    assert_includes @response.body, "User-agent: Bubbles"
  end
end
