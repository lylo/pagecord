require "test_helper"

class PageViewTest < ActiveSupport::TestCase
  test "should detect bot user agents" do
    assert PageView.bot_user_agent?("Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)")
    assert PageView.bot_user_agent?("facebookexternalhit/1.1")
    assert PageView.bot_user_agent?("Mastodon/4.0.0")
    assert PageView.bot_user_agent?("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) HeadlessChrome/159.0.0.0 Safari/537.36")
    assert PageView.bot_user_agent?("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko; compatible; Claude-Agent/1.0) Chrome/159.0.0.0 Safari/537.36")
    assert_not PageView.bot_user_agent?("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36")
  end

  test "should count people reading inside the LinkedIn and X apps but not their link crawlers" do
    assert_not PageView.bot_user_agent?("Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 [LinkedInApp]/9.32.6682")
    assert_not PageView.bot_user_agent?("Mozilla/5.0 (iPhone; CPU iPhone OS 27_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/24C69 Twitter for iPhone/12.53")
    assert PageView.bot_user_agent?("LinkedInBot/1.0 (compatible; Mozilla/5.0; Apache-HttpClient +http://www.linkedin.com)")
    assert PageView.bot_user_agent?("Twitterbot/1.0")
  end

  test "should generate consistent visitor hash" do
    hash1 = PageView.generate_visitor_hash("127.0.0.1", "test-agent", Date.current)
    hash2 = PageView.generate_visitor_hash("127.0.0.1", "test-agent", Date.current)
    assert_equal hash1, hash2

    # Different day should generate different hash
    hash3 = PageView.generate_visitor_hash("127.0.0.1", "test-agent", 1.day.ago)
    assert_not_equal hash1, hash3
  end

  test "visitor hash depends on the salt" do
    hashes = %w[one two].map do |salt|
      with_env("SALT" => salt) { PageView.generate_visitor_hash("127.0.0.1", "test-agent") }
    end

    assert_not_equal hashes.first, hashes.last
  end

  test "should track unique views correctly" do
    blog = blogs(:joel)
    post = posts(:one)

    # First view should be created and is unique
    view1 = PageView.track(
      blog: blog, post: post,
      ip: "127.0.0.1",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test-post",
      country_code: "US"
    )
    assert view1.is_unique?

    # Second view from same visitor on same day should not be tracked (returns nil)
    view2 = PageView.track(
      blog: blog, post: post,
      ip: "127.0.0.1",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test-post",
      country_code: "US"
    )
    assert_nil view2
  end

  test "should parse path and query string correctly" do
    # Test basic path without query
    path, query = PageView.send(:parse_path_and_query, "/blog/post")
    assert_equal "/blog/post", path
    assert_nil query

    # Test path with simple query
    path, query = PageView.send(:parse_path_and_query, "/blog/post?ref=twitter")
    assert_equal "/blog/post", path
    assert_equal "ref=twitter", query

    # Test path with multiple query parameters
    path, query = PageView.send(:parse_path_and_query, "/post?utm_source=facebook&utm_medium=social&utm_campaign=test")
    assert_equal "/post", path
    assert_equal "utm_source=facebook&utm_medium=social&utm_campaign=test", query

    # Test root path
    path, query = PageView.send(:parse_path_and_query, "/")
    assert_equal "/", path
    assert_nil query

    # Test trailing slash normalisation
    path, query = PageView.send(:parse_path_and_query, "/post/")
    assert_equal "/post", path
    assert_nil query

    # Test root path with query
    path, query = PageView.send(:parse_path_and_query, "/?ref=homepage")
    assert_equal "/", path
    assert_equal "ref=homepage", query

    # Test empty/nil paths
    path, query = PageView.send(:parse_path_and_query, "")
    assert_nil path
    assert_nil query

    path, query = PageView.send(:parse_path_and_query, nil)
    assert_nil path
    assert_nil query

    # Test query string with special characters
    path, query = PageView.send(:parse_path_and_query, "/post?trk=comments_comments-list_comment-text")
    assert_equal "/post", path
    assert_equal "trk=comments_comments-list_comment-text", query
  end

  test "should store path and query string separately when tracking" do
    blog = blogs(:joel)
    post = posts(:one)

    # Track a page view with query parameters
    view = PageView.track(
      blog: blog, post: post,
      ip: "127.0.0.1",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test-post?utm_source=twitter&ref=social",
      country_code: "US"
    )

    assert_equal "/test-post", view.path
    assert_equal "utm_source=twitter&ref=social", view.query_string
    assert_equal blog, view.blog
    assert_equal post, view.post
  end

  test "should handle malformed URLs gracefully" do
    # Test URL with scheme but no path (becomes root path)
    path, query = PageView.send(:parse_path_and_query, "not-a-valid-url://malformed")
    assert_equal "/", path  # Empty path becomes root
    assert_nil query

    # Test truly malformed URL that causes parse error
    path, query = PageView.send(:parse_path_and_query, "http://[invalid:url")
    assert_equal "http://[invalid:url", path  # Falls back to original
    assert_nil query

    # Test URL with only query string (no path)
    path, query = PageView.send(:parse_path_and_query, "?just=query")
    assert_equal "/", path  # Defaults to root
    assert_equal "just=query", query
  end

  test "should store referrer_domain when tracking" do
    blog = blogs(:joel)
    post = posts(:one)

    view = PageView.track(
      blog: blog, post: post,
      ip: "10.0.0.1",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test",
      referrer: "https://www.google.com/search?q=test",
      country_code: "US"
    )

    assert_equal "google.com", view.referrer_domain
  end

  test "should store nil referrer_domain for direct traffic" do
    blog = blogs(:joel)
    post = posts(:one)

    view = PageView.track(
      blog: blog, post: post,
      ip: "10.0.0.2",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test",
      country_code: "US"
    )

    assert_nil view.referrer_domain
  end

  test "should store country from country_code" do
    blog = blogs(:joel)
    post = posts(:one)

    view = PageView.track(
      blog: blog, post: post,
      ip: "10.0.0.3",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test",
      country_code: "DE"
    )

    assert_equal "DE", view.country
  end

  test "should store nil country when country_code is XX" do
    blog = blogs(:joel)
    post = posts(:one)

    view = PageView.track(
      blog: blog, post: post,
      ip: "10.0.0.4",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test",
      country_code: "XX"
    )

    assert_nil view.country
  end

  test "should store nil country when country_code is nil" do
    blog = blogs(:joel)
    post = posts(:one)

    view = PageView.track(
      blog: blog, post: post,
      ip: "10.0.0.5",
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
      path: "/test"
    )

    assert_nil view.country
  end
end
