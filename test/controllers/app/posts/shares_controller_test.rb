require "test_helper"

class App::Posts::SharesControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest
  include ActiveJob::TestHelper

  setup do
    users(:joel).update!(features: [ "sharing" ])
    login_as users(:joel)
    Bluesky.any_instance.stubs(:verify).returns(true)
    blogs(:joel).social_accounts.create!(platform: :bluesky, handle: "joel.bsky.social", secret: "abcd")
    @post = posts(:photography_and_tech)
  end

  test "create shares the post there and then" do
    Bluesky.any_instance.stubs(:post).returns("https://bsky.app/profile/joel.bsky.social/post/abc")

    post app_post_share_path(@post)

    assert_redirected_to edit_app_post_path(@post)
    assert @post.shares.sole.delivered?

    follow_redirect!
    assert_select "turbo-frame#post_share a[href='https://bsky.app/profile/joel.bsky.social/post/abc']", text: "Bluesky"
  end

  test "destroy cancels a pending share" do
    @post.shares.create!(social_account: blogs(:joel).social_accounts.sole)

    assert_difference "Post::Share.count", -1 do
      delete app_post_share_path(@post)
    end

    assert_redirected_to edit_app_post_path(@post)
  end

  test "publishing says the post will be shared" do
    travel_to Time.utc(2026, 12, 17, 15, 11) do
      post app_posts_path, params: { context_blog_id: blogs(:joel).id, post: { title: "Hello", content: "World" } }
    end

    get app_posts_path
    assert_select "span", text: /Sharing at \d\d:\d\d|Sharing shortly/
    assert_equal "Post published. Sharing to Bluesky at #{Time.utc(2026, 12, 17, 15, 16).in_time_zone(users(:joel).timezone).strftime("%H:%M")}.", flash[:notice]
  end

  test "the editor offers to share, then to cancel or share now" do
    get edit_app_post_path(@post)
    assert_select "turbo-frame#post_share button", text: "Share"

    @post.shares.create!(social_account: blogs(:joel).social_accounts.sole)
    get edit_app_post_path(@post)
    assert_select "turbo-frame#post_share button", text: "Cancel"
    assert_select "turbo-frame#post_share button", text: "Share now"
  end
end
