require "test_helper"

class RoutingHelperTest < ActionView::TestCase
  include RoutingHelper

  test "rss_feed_url uses subdomain as the URL host" do
    blog = blogs(:joel)

    url = rss_feed_url(blog, tag: "photography")

    assert_equal "http://#{blog.subdomain}.example.com/feed.xml?tag=photography", url
    refute_includes url, "host="
  end

  test "rss_feed_url uses custom domain as the URL host" do
    blog = blogs(:annie)

    url = rss_feed_url(blog, tag: "photography")

    assert_equal "http://#{blog.custom_domain}/feed.xml?tag=photography", url
    refute_includes url, "host="
  end

  test "rss_feed_path does not leak host into the query string" do
    blog = blogs(:joel)

    path = rss_feed_path(blog)

    assert_equal "/feed.xml", path
    refute_includes path, "host="
  end

  test "a draft or scheduled post has a preview url and no published url" do
    scheduled = posts(:one).tap { it.published_at = 1.day.from_now }

    [ posts(:joel_draft), scheduled ].each do |post|
      assert_nil published_post_url(post)
      assert_equal "http://joel.example.com/previews/#{post.signed_id(purpose: :preview)}", preview_post_url(post)
    end
  end

  test "a live post has a published url and no preview url" do
    assert published_post_url(posts(:one))
    assert_nil preview_post_url(posts(:one))
  end

  test "previews are on the blog's custom domain" do
    draft = posts(:four).tap { it.status = :draft }

    assert_equal draft.blog.custom_domain, URI(preview_post_url(draft)).host
  end
end
