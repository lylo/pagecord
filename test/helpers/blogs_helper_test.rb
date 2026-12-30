require "test_helper"
require "mocha/minitest"

class BlogsHelperTest < ActionView::TestCase
  include BlogsHelper

  test "blog title" do
    blog = blogs(:joel)
    assert_equal "Posts from @#{blog.subdomain}", blog_title(blog)

    blog.title = "My blog"
    assert_equal "My blog", blog_title(blog)
  end

  test "blog title prioritizes seo_title over title" do
    blog = blogs(:joel)
    blog.title = "Display Title"
    blog.seo_title = "SEO Title"
    assert_equal "SEO Title", blog_title(blog)
  end

  test "blog_description with no bio" do
    blog = blogs(:joel)
    blog.title = "My blog"
    blog.bio = nil
    assert_equal "My blog", blog_description(blog)
  end

  test "blog_description with bio" do
    blog = blogs(:joel)
    bio = <<~BIO
    Photographer

    https://pagecord.com/joel
    BIO

    assert_equal bio.strip, blog_description(blog)
  end

  test "blog title with home page" do
    blog = blogs(:joel)
    blog.title = "My blog"
    blog.update! home_page: posts(:about)
    assert_equal "My blog", blog_title(blog)
  end

  test "page_title falls back to updated_at when post has no title, words or published_at" do
    blog = blogs(:joel)
    post = posts(:joel_titleless)
    post.update_columns(title: nil, text_summary: "", published_at: nil)

    @post = post
    @blog = blog

    assert_nothing_raised { page_title }
    assert_includes page_title, blog_title(blog)
    assert_includes page_title, post.display_date_in_user_timezone.to_formatted_s(:long)
  end

  test "page_title with post that has a title" do
    blog = blogs(:joel)
    post = posts(:one)
    post.title = "My Post Title"

    @post = post
    @blog = blog

    assert_equal "My Post Title - #{blog.display_name}", page_title
  end

  test "page_title uses the words of a post without a title" do
    @blog = blogs(:joel)
    @post = @blog.posts.create!(content: "<p>Low tide https://example.com/tide.jpg</p>")

    assert_equal "Low tide - #{@blog.display_name}", page_title
  end

  test "page_title and description use a note's words and leave out its links" do
    @blog = blogs(:joel)
    @note = @blog.notes.new(text: "Low tide https://example.com/tide.jpg")

    assert_equal "Low tide - #{@blog.display_name}", page_title
    assert_equal "Low tide", meta_description
  end

  test "page_title is the blog and date when a post or note is only a link" do
    @blog = blogs(:joel)
    time = Time.zone.local(2026, 12, 30, 8, 18)

    @note = @blog.notes.new(text: "https://example.com/tide.jpg", created_at: time)
    assert_equal "#{blog_title(@blog)} - December 30, 2026 08:18", page_title
    assert_equal "", meta_description

    @post = @blog.posts.create!(content: "<p>https://example.com/tide.jpg</p>", published_at: time)
    assert_equal "#{blog_title(@blog)} - #{@post.display_date_in_user_timezone.to_formatted_s(:long)}", page_title
  end

  test "content_type_class names every kind of blog page" do
    @blog = blogs(:joel)

    assert_equal "index", content_type_class

    @post = posts(:one)
    assert_equal "post", content_type_class

    @post.is_page = true
    assert_equal "page", content_type_class

    @post.is_home_page = true
    assert_equal "home-page", content_type_class
  end

  test "open graph type stays a valid og:type" do
    @blog = blogs(:joel)
    assert_equal "website", page_type

    @post = posts(:one)
    assert_equal "article", page_type
  end
end
