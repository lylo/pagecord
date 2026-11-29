require "test_helper"

class Blogs::PageViewsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest
  include ActiveJob::TestHelper

  def setup
    @blog = blogs(:joel)
    @post = posts(:one)
    host! "#{@blog.subdomain}.example.com"
  end

  test "should create page view for blog index" do
    assert_difference("PageView.count", 1) do
      perform_enqueued_jobs do
        post blog_page_views_path,
             params: { path: "/" }.to_json,
             headers: json_headers
      end
    end

    assert_response :no_content

    page_view = PageView.last
    assert_equal @blog, page_view.blog
    assert_nil page_view.post
    assert page_view.is_unique?
  end

  test "counts a visitor's day in UTC whatever the author's timezone" do
    @blog.user.update!(timezone: "Helsinki")

    post blog_page_views_path, params: { path: "/" }.to_json, headers: json_headers

    assert_equal "UTC", enqueued_jobs.last["timezone"]
  end

  test "should create page view for specific post" do
    assert_difference("PageView.count", 1) do
      perform_enqueued_jobs do
        post blog_page_views_path,
             params: { path: "/posts/#{@post.slug}", post_token: @post.token }.to_json,
             headers: json_headers
      end
    end

    assert_response :no_content

    page_view = PageView.last
    assert_equal @blog, page_view.blog
    assert_equal @post, page_view.post
    assert page_view.is_unique?
  end

  test "should handle referrer" do
    referrer_url = "https://google.com/search"

    perform_enqueued_jobs do
      post blog_page_views_path,
           params: { path: "/", referrer: referrer_url }.to_json,
           headers: json_headers
    end

    page_view = PageView.last
    assert_equal referrer_url, page_view.referrer
  end

  test "should handle invalid post token gracefully" do
    assert_difference("PageView.count", 1) do
      perform_enqueued_jobs do
        post blog_page_views_path,
             params: { path: "/", post_token: "invalid-token" }.to_json,
             headers: json_headers
      end
    end

    page_view = PageView.last
    assert_nil page_view.post
  end

  test "should not enqueue job for bot user agent" do
    assert_no_enqueued_jobs only: TrackPageViewJob do
      post blog_page_views_path,
           params: { path: "/" }.to_json,
           headers: { "Content-Type" => "application/json", "User-Agent" => "Googlebot/2.1" }
    end
  end

  test "should not track a CSS preview" do
    assert_no_enqueued_jobs only: TrackPageViewJob do
      post blog_page_views_path,
           params: { path: "/previews/css/abc123" }.to_json,
           headers: json_headers
    end

    assert_response :no_content
  end

  test "should not track a click through from the app" do
    assert_no_enqueued_jobs only: TrackPageViewJob do
      post blog_page_views_path,
           params: { path: "/?ref=app", referrer: "https://#{Rails.application.config.x.domain}/" }.to_json,
           headers: json_headers
    end
  end

  test "should track an app link shared somewhere else" do
    assert_enqueued_jobs 1, only: TrackPageViewJob do
      post blog_page_views_path,
           params: { path: "/?ref=app", referrer: "https://example.org/" }.to_json,
           headers: json_headers
    end
  end

  test "should track visits from the Pagecord site" do
    assert_enqueued_jobs 1, only: TrackPageViewJob do
      post blog_page_views_path,
           params: { path: "/", referrer: "https://#{Rails.application.config.x.domain}/" }.to_json,
           headers: json_headers
    end
  end

  test "should track direct visits from logged in blog owner on blog subdomain" do
    login_as(@blog.user)
    host! "#{@blog.subdomain}.example.com"

    assert_difference("PageView.count", 1) do
      perform_enqueued_jobs do
        post blog_page_views_path,
             params: { path: "/" }.to_json,
             headers: json_headers
      end
    end

    assert_response :no_content
  end

  test "should ignore app session cookies on blog subdomains" do
    login_as(@blog.user)
    session_cookie = cookies[Rails.application.config.session_options[:key]]
    host! "#{@blog.subdomain}.example.com"

    assert_difference("PageView.count", 1) do
      perform_enqueued_jobs do
        post blog_page_views_path,
             params: { path: "/" }.to_json,
             headers: json_headers.merge("Cookie" => "#{Rails.application.config.session_options[:key]}=#{session_cookie}")
      end
    end

    assert_response :no_content
  end

  test "should track unique visitors only" do
    # First request should be unique
    assert_difference("PageView.count", 1) do
      perform_enqueued_jobs do
        post blog_page_views_path,
             params: { path: "/" }.to_json,
             headers: json_headers
      end
    end

    # Second request from same IP/UA on same day should not record page view
    assert_no_difference("PageView.count") do
      perform_enqueued_jobs do
        post blog_page_views_path,
             params: { path: "/" }.to_json,
             headers: json_headers
      end
    end
  end

  private

    def json_headers
      { "Content-Type" => "application/json", "User-Agent" => "Mozilla/5.0 (Test Browser)" }
    end
end
