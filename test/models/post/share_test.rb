require "test_helper"

class Post::ShareTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    Bluesky.any_instance.stubs(:verify).returns(true)
    @blog = blogs(:joel)
    @blog.user.update!(features: [ "sharing" ])
    @account = @blog.social_accounts.create!(platform: :bluesky, handle: "@Joel.bsky.social", secret: "abcd-efgh-ijkl-mnop")
  end

  test "publishing a post queues a share five minutes later" do
    assert_enqueued_with(job: Post::Share::DeliverJob, at: 5.minutes.from_now) do
      freeze_time { @blog.posts.create!(title: "Hello", content: "World") }
    end

    assert Post.last.shares.sole.pending?
  end

  test "a post is shared once however often it is published" do
    post = @blog.posts.create!(title: "Hello", content: "World")
    post.unpublish!

    assert_no_difference "Post::Share.count" do
      post.publish!
    end
  end

  test "a draft, a page, a hidden post and a backdated post are not shared" do
    assert_no_difference "Post::Share.count" do
      @blog.posts.create!(title: "Draft", content: "World", status: :draft)
      @blog.pages.create!(title: "Page", content: "World", is_page: true)
      @blog.posts.create!(title: "Hidden", content: "World", hidden: true)
      @blog.posts.create!(title: "Old", content: "World", published_at: 2.days.ago)
    end
  end

  test "a scheduled post is shared when it is released" do
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 1.hour.from_now)
    assert_empty post.shares

    travel_to 1.hour.from_now + 1.second do
      post.release
    end

    assert post.shares.sole.pending?
  end

  test "posts on a blog without a subscription are not shared" do
    blog = blogs(:vivian)
    blog.social_accounts.create!(platform: :bluesky, handle: "vivian.bsky.social", secret: "abcd")

    assert_no_difference "Post::Share.count" do
      blog.posts.create!(title: "Hello", content: "World")
    end
  end

  test "a titled post is shared as its title with a link card" do
    share = share_for(title: "A title", content: "Some words")

    assert_equal "A title", share.text
    assert_equal "A title", share.card[:title]
    assert_match "joel.", share.card[:uri]
  end

  test "a short untitled post is shared whole, without a link card" do
    share = share_for(content: "Just a quick note")

    assert_equal "Just a quick note", share.text
    assert_nil share.card
  end

  test "a short untitled post keeps its paragraphs and links" do
    share = share_for(content: '<p>Reading <a href="https://example.com/essay">this essay</a> today.</p><p>Recommended.</p>')

    assert_equal "Reading this essay today.\n\nRecommended.", share.text
    assert_equal [ { from: 8, to: 18, uri: "https://example.com/essay" } ], share.links
    assert_nil share.card
  end

  test "an untitled photo post is shared as the photo, without a link card" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")
    share = share_for(content: ActionText::Attachment.from_attachable(blob, alt: "The night sky").to_html)

    image = share.images.sole
    assert_equal "", share.text
    assert_equal "The night sky", image[:alt]
    assert_operator image[:data].bytesize, :<=, Bluesky::IMAGE_LIMIT
    assert_nil share.card
  end

  test "a photo post with no words takes its text from the caption" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")
    share = share_for(content: ActionText::Attachment.from_attachable(blob, caption: "Orion, last night").to_html)

    assert_equal "Orion, last night", share.text
    assert_equal 1, share.images.size
    assert_nil share.card
  end

  test "a photo post with words of its own leaves the caption out" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")
    share = share_for(content: "<p>Clear skies.</p>#{ActionText::Attachment.from_attachable(blob, caption: "Orion, last night").to_html}")

    assert_equal "Clear skies.", share.text
  end

  test "a titled post with a photo keeps its link card" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")
    share = share_for(title: "Stars", content: ActionText::Attachment.from_attachable(blob).to_html)

    assert_empty share.images
    assert share.card
  end

  test "a long untitled post is cut at a word with an ellipsis and a link card" do
    share = share_for(content: "word " * 100)

    assert_equal 300, share.text.length
    assert share.text.end_with?("word…")
    assert share.card
  end

  test "nothing is shared without the sharing feature" do
    @blog.user.update!(features: [])

    assert_no_difference -> { Post::Share.count } do
      @blog.posts.create!(title: "Hello", content: "World")
    end
  end

  test "deliver sends the post's language" do
    share = share_for(title: "Un titre", content: "Quelques mots", locale: "fr")
    Bluesky.any_instance.expects(:post).with(has_entry(language: "fr")).returns("https://bsky.app/profile/joel.bsky.social/post/abc")

    share.deliver
  end

  test "deliver sends the post's tags" do
    share = share_for(title: "A title", content: "Some words", tags_string: "film, photography")
    Bluesky.any_instance.expects(:post).with(has_entry(tags: %w[ film photography ])).returns("https://bsky.app/profile/joel.bsky.social/post/abc")

    share.deliver
  end

  test "deliver records the address of the shared post" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.expects(:post).with(text: "A title", links: [], images: [], card: share.card, tags: [], language: "en").returns("https://bsky.app/profile/joel.bsky.social/post/abc")

    share.deliver

    assert share.delivered?
    assert_equal "https://bsky.app/profile/joel.bsky.social/post/abc", share.url
  end

  test "deliver records why Bluesky refused" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.stubs(:post).raises(Bluesky::Error, "Bluesky didn't accept that handle and app password.")

    share.deliver

    assert share.failed?
    assert_equal "Bluesky didn't accept that handle and app password.", share.error
  end

  test "deliver does nothing once the post is hidden" do
    share = share_for(title: "A title", content: "Some words")
    share.post.update!(hidden: true)
    Bluesky.any_instance.expects(:post).never

    share.deliver

    assert share.pending?
  end

  test "sharing now retries a failed share" do
    share = share_for(title: "A title", content: "Some words")
    share.update!(error: "Bluesky couldn't be reached.")
    Bluesky.any_instance.stubs(:post).returns("https://bsky.app/profile/joel.bsky.social/post/abc")

    share.post.share_now

    assert share.reload.delivered?
    assert_nil share.error
  end

  test "the app password is encrypted" do
    stored = Blog::SocialAccount.connection.select_value("SELECT secret FROM blog_social_accounts WHERE id = #{@account.id}")

    assert_not_includes stored, "abcd-efgh"
    assert_equal "joel.bsky.social", @account.handle
  end

  test "sharing is offered for a fortnight after publishing" do
    post = posts(:one)
    post.blog.user.stubs(:subscribed?).returns(true)

    post.published_at = 13.days.ago
    assert post.share_offered?

    post.published_at = 15.days.ago
    assert_not post.share_offered?
  end

  private
    def share_for(**attributes)
      Post::Share.any_instance.stubs(:open_graph_image_url).returns(nil)
      @blog.posts.create!(**attributes).shares.sole
    end
end
