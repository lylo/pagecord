require "test_helper"

class BlueskyTest < ActiveSupport::TestCase
  setup do
    @bluesky = Bluesky.new(handle: "joel.bsky.social", app_password: "abcd")
    @bluesky.stubs(:session).returns("did" => "did:plc:joel", "handle" => "joel.bsky.social")
  end

  test "a post with no images or card has no embed" do
    @bluesky.expects(:call).with("com.atproto.repo.createRecord", has_entry(record: Not(has_key(:embed)))).returns("uri" => "at://did:plc:joel/app.bsky.feed.post/abc")

    assert_equal "https://bsky.app/profile/joel.bsky.social/post/abc", @bluesky.post(text: "Just words")
  end

  test "a post carries at most eight tags" do
    @bluesky.expects(:call).with("com.atproto.repo.createRecord", has_entry(record: has_entry(tags: ("a".."h").to_a))).returns("uri" => "at://did:plc:joel/app.bsky.feed.post/abc")

    @bluesky.post(text: "Just words", tags: ("a".."j").to_a)
  end
end
