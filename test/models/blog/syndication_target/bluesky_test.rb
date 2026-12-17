require "test_helper"

class Blog::SyndicationTarget::BlueskyTest < ActiveSupport::TestCase
  include BlueskyStubs

  setup do
    @blog = blogs(:joel)
    @target = connect_bluesky(@blog)
  end

  test "an account is known by its Bluesky identity, so a new handle doesn't break it" do
    assert_equal "did:plc:joel", @target.uid
    assert_equal "joel.bsky.social", @target.handle

    Bluesky.expects(:new).with(identifier: "did:plc:joel", app_password: APP_PASSWORD).returns(stub(post: SHARED_URL, handle: "joel.example.com"))
    syndication = @blog.posts.create!(title: "A title", content: "Some words").syndications.sole

    syndication.deliver

    assert syndication.delivered?
    assert_equal "joel.example.com", @target.reload.handle
  end

  test "an account needs an app password, not a main password" do
    target = @blog.syndication_targets.new(service: "bluesky", handle: "joel.bsky.social", secret: "my main password")
    Bluesky.expects(:new).never

    assert_not target.valid?
    assert_match "isn't an app password", target.errors.full_messages.to_sentence
  end

  test "the app password is encrypted" do
    stored = Blog::SyndicationTarget.connection.select_value("SELECT secret FROM blog_syndication_targets WHERE id = #{@target.id}")

    assert_not_includes stored, "abcd-efgh"
  end

  test "a service Pagecord doesn't syndicate to can't be connected" do
    assert_raises(ActiveRecord::SubclassNotFound) { @blog.syndication_targets.new(service: "Bluesky::Copy") }
  end
end
