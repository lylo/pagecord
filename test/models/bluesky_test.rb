require "test_helper"

class BlueskyTest < ActiveSupport::TestCase
  include BlueskyStubs

  KEY = "3n4utzr3rr72v"

  setup do
    stub_bluesky_account
    @bluesky = Bluesky.new(identifier: "did:plc:joel", app_password: APP_PASSWORD)
  end

  test "a record key is thirteen sortable characters that differ by time and by sequence" do
    time = Time.utc(2026, 12, 17, 15, 0, 0)

    key = Bluesky.record_key(time, 1)

    assert_match(/\A[2-7a-j][2-7a-z]{12}\z/, key)
    assert_equal key, Bluesky.record_key(time, 1)
    assert_not_equal key, Bluesky.record_key(time, 2)
    assert_operator key, :<, Bluesky.record_key(time + 1.second, 1)
  end

  test "post creates the record under the key it was given" do
    @bluesky.expects(:call).with("com.atproto.repo.createRecord", has_entries(repo: "did:plc:joel", rkey: KEY))

    assert_equal "https://bsky.app/profile/joel.bsky.social/post/#{KEY}", @bluesky.post(key: KEY, text: "Just words")
  end

  test "post creates nothing when the key is already on Bluesky" do
    @bluesky.stubs(:posted?).with(KEY).returns(true)
    @bluesky.expects(:call).never

    assert_equal "https://bsky.app/profile/joel.bsky.social/post/#{KEY}", @bluesky.post(key: KEY, text: "Just words")
  end

  test "a post with no images or card has no embed" do
    @bluesky.expects(:call).with("com.atproto.repo.createRecord", has_entry(record: Not(has_key(:embed))))

    @bluesky.post(key: KEY, text: "Just words")
  end

  test "a post carries at most eight tags" do
    @bluesky.expects(:call).with("com.atproto.repo.createRecord", has_entry(record: has_entry(tags: ("a".."h").to_a)))

    @bluesky.post(key: KEY, text: "Just words", tags: ("a".."j").to_a)
  end

  test "a card's image is uploaded as its thumbnail" do
    image = { data: "jpeg", content_type: "image/jpeg" }
    @bluesky.expects(:upload).with(image).returns("ref" => "blob")
    @bluesky.expects(:call).with("com.atproto.repo.createRecord", has_entry(record: has_entry(embed: has_entry(external: has_entries(uri: "https://example.com/post", thumb: { "ref" => "blob" })))))

    @bluesky.post(key: KEY, text: "A title", card: { uri: "https://example.com/post", title: "A title", description: "Words", image: image })
  end

  test "a refused sign-in is unauthorised, a refused post is not explained to the customer" do
    HTTParty.stubs(:post).returns(stub(success?: false, code: 401, body: '{"message":"Invalid identifier or password"}'))
    assert_raises(Bluesky::Unauthorized) { @bluesky.send(:request, "com.atproto.server.createSession", body: "{}", headers: {}) }

    HTTParty.stubs(:post).returns(stub(success?: false, code: 400, body: '{"message":"Invalid app.bsky.feed.post record"}'))
    error = assert_raises(Bluesky::Error) { @bluesky.send(:request, "com.atproto.repo.createRecord", body: "{}", headers: {}) }
    assert_equal "Bluesky didn't accept this post.", error.message
  end

  test "a refused connection is reported as Bluesky being unreachable" do
    HTTParty.stubs(:post).raises(Errno::ECONNREFUSED)

    error = assert_raises(Bluesky::Error) { @bluesky.send(:request, "com.atproto.repo.createRecord", body: "{}", headers: {}) }
    assert_equal "Bluesky couldn't be reached. Try again in a few minutes.", error.message
  end
end
