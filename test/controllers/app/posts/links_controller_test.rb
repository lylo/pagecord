require "test_helper"

class App::Posts::LinksControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @blog = blogs(:joel)
    @blog.all_posts.update_search_vectors
    login_as users(:joel)
  end

  test "should find posts with their URLs" do
    get app_posts_links_path(search: "street")

    assert_response :success
    assert_select "turbo-frame#post_links button[data-post-links-url-param=?]", "http://#{@blog.host}/#{posts(:one).slug}", text: /The Art of Street Photography/
  end

  test "should list the latest posts without a search" do
    get app_posts_links_path

    assert_response :success
    assert_select "button:first-of-type[data-post-links-url-param=?]", "http://#{@blog.host}/#{posts(:one).slug}"
  end

  test "should find pages as well as posts" do
    get app_posts_links_path(search: "about")

    assert_select "button[data-post-links-url-param=?]", "http://#{@blog.host}/#{posts(:about).slug}"
  end

  test "should put title matches ahead of newer posts that only mention the term" do
    titled = @blog.posts.create!(title: "Quokkas", content: "<p>Marsupials</p>", published_at: 1.month.ago)
    @blog.posts.create!(title: "Holiday", content: "<p>We saw quokkas</p>", published_at: 1.hour.ago)
    @blog.posts.create!(content: "<p>More quokkas</p>", published_at: 2.hours.ago)

    get app_posts_links_path(search: "quokkas")

    assert_select "button", 3
    assert_select "button:first-of-type[data-post-links-url-param=?]", "http://#{@blog.host}/#{titled.slug}"
  end

  test "should leave out drafts, scheduled posts, trashed posts and other blogs" do
    content = "<p>Wombats</p>"
    @blog.posts.create!(title: "Draft", content: content, status: :draft)
    @blog.posts.create!(title: "Scheduled", content: content, published_at: 1.day.from_now)
    @blog.posts.create!(title: "Trashed", content: content).discard
    blogs(:vivian).posts.create!(title: "Elsewhere", content: content)

    get app_posts_links_path(search: "wombats")

    assert_select "button", 0
    assert_select "p", text: "No posts found"
  end

  test "should leave out the home page" do
    @blog.update!(home_page_id: posts(:about).id)

    get app_posts_links_path(search: "about")

    assert_select "button[data-post-links-url-param=?]", "http://#{@blog.host}/#{posts(:about).slug}", 0
  end

  test "should require a login" do
    logout

    get app_posts_links_path

    assert_redirected_to login_path
  end
end
