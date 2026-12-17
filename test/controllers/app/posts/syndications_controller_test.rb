require "test_helper"

class App::Posts::SyndicationsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest
  include ActiveJob::TestHelper
  include BlueskyStubs

  setup do
    @target = connect_bluesky(blogs(:joel))
    login_as users(:joel)
    @post = posts(:photography_and_tech)
    @post.update!(published_at: 1.hour.ago)
  end

  test "create queues the syndication, and the editor waits for it" do
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)

    post app_post_syndication_path(@post)

    assert_redirected_to edit_app_post_path(@post)
    follow_redirect!
    assert_select "turbo-frame#post_syndication [data-frame-refresh-target=waiting]", text: /Sharing to Bluesky…/
    assert_select "turbo-frame#post_syndication button", count: 0

    perform_enqueued_jobs
    assert @post.syndications.sole.delivered?

    get edit_app_post_path(@post)
    assert_select "turbo-frame#post_syndication a[href='#{SHARED_URL}']", text: "Bluesky"
  end

  test "show renders only the band, for the editor to poll" do
    @post.syndications.create!(target: @target, due_at: 1.minute.ago)

    get app_post_syndication_path(@post)

    assert_response :success
    assert_select "turbo-frame#post_syndication[aria-live=polite]", text: /Sharing to Bluesky…/
    assert_select "form#post-form", count: 0
  end

  test "create shares nothing from a post published over a fortnight ago" do
    @post.update!(published_at: 15.days.ago)
    Bluesky.any_instance.expects(:post).never

    post app_post_syndication_path(@post)

    assert_empty @post.syndications
  end

  test "create shares nothing without the syndication feature, and stays in the editor" do
    users(:joel).update!(features: [])
    Bluesky.any_instance.expects(:post).never

    post app_post_syndication_path(@post)

    assert_redirected_to edit_app_post_path(@post)
    assert_empty @post.syndications
  end

  test "create can't reach another blog's post" do
    post app_post_syndication_path(posts(:three))

    assert_response :not_found
  end

  test "destroy cancels a pending syndication, and the editor offers to share again" do
    syndication = @post.syndications.create!(target: @target)

    delete app_post_syndication_path(@post)

    assert syndication.reload.cancelled?
    follow_redirect!
    assert_select "turbo-frame#post_syndication button", text: "Share"
  end

  test "destroy dismisses a failed syndication" do
    syndication = @post.syndications.create!(target: @target, error: "Bluesky couldn't be reached.")

    delete app_post_syndication_path(@post)

    assert syndication.reload.cancelled?
    follow_redirect!
    assert_select "turbo-frame#post_syndication button", text: "Try again", count: 0
    assert_select "turbo-frame#post_syndication button", text: "Share"
  end

  test "the posts list stops marking an unshared post after a fortnight" do
    @post.syndications.create!(target: @target, error: "Bluesky couldn't be reached.")
    @post.update!(published_at: 15.days.ago)

    get app_posts_path

    assert_select "span", text: "Not shared", count: 0
  end

  test "publishing says the post will be shared" do
    travel_to Time.utc(2026, 12, 17, 15, 11) do
      post app_posts_path, params: { context_blog_id: blogs(:joel).id, post: { title: "Hello", content: "World" } }

      assert_equal "Post published. Sharing to Bluesky at #{Time.utc(2026, 12, 17, 15, 16).in_time_zone(users(:joel).timezone).strftime("%H:%M")}.", flash[:notice]
      get app_posts_path
      assert_select "span", text: /Sharing at \d\d:\d\d/
    end
  end

  test "publishing says when the post is one too many to share" do
    Post::Syndicatable::BURST_LIMIT.times { blogs(:joel).posts.create!(title: "Imported", content: "World") }

    post app_posts_path, params: { context_blog_id: blogs(:joel).id, post: { title: "Hello", content: "World" } }

    assert_equal "Post published. Too many posts were shared at once, so this one wasn't shared automatically.", flash[:notice]
  end

  test "the posts list marks a post that wasn't shared" do
    @post.syndications.create!(target: @target, error: "Bluesky couldn't be reached.")

    get app_posts_path

    assert_select "span", text: "Not shared"
  end

  test "the editor offers to share, then to cancel or share now, then to try again" do
    get edit_app_post_path(@post)
    assert_select "turbo-frame#post_syndication button", text: "Share"

    syndication = @post.syndications.create!(target: @target)
    get edit_app_post_path(@post)
    assert_select "turbo-frame#post_syndication button", text: "Cancel"
    assert_select "turbo-frame#post_syndication button", text: "Share now"

    syndication.update!(error: "Bluesky couldn't be reached.")
    get edit_app_post_path(@post)
    assert_select "turbo-frame#post_syndication button", text: "Try again"
  end

  test "the editor and the list treat a syndication that never ran as not shared" do
    @post.syndications.create!(target: @target, due_at: 20.minutes.ago)

    get edit_app_post_path(@post)
    assert_select "turbo-frame#post_syndication button", text: "Try again"

    get app_posts_path
    assert_select "span", text: "Not shared"
  end

  test "the editor says nothing about sharing once the syndication feature is off" do
    @post.syndications.create!(target: @target, delivered_at: Time.current, url: SHARED_URL)
    users(:joel).update!(features: [])

    get edit_app_post_path(@post)

    assert_select "turbo-frame#post_syndication *", count: 0
  end

  test "the editor says nothing about sharing once the account is disconnected" do
    @post.syndications.create!(target: @target, delivered_at: Time.current, url: SHARED_URL)
    @target.destroy!

    get edit_app_post_path(@post)

    assert_select "turbo-frame#post_syndication *", count: 0
    assert @post.syndications.sole.delivered?
  end
end
