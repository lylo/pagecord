require "test_helper"

class Post::ShareTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include BlueskyStubs

  setup do
    @blog = blogs(:joel)
    @account = connect_bluesky(@blog)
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

  test "an account set to manual shares nothing by itself, only when asked" do
    @account.update!(automatic: false)
    post = @blog.posts.create!(title: "Hello", content: "World")
    assert_empty post.shares

    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)
    perform_enqueued_jobs { post.share_now }

    assert post.shares.sole.delivered?
  end

  test "switching to manual cancels what was waiting to go" do
    share = share_for(title: "A title", content: "Some words")

    @account.update!(automatic: false)

    assert share.reload.cancelled?
  end

  test "a manual account shares nothing when a scheduled post is released" do
    @account.update!(automatic: false)
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 1.hour.from_now)

    travel_to 1.hour.from_now + 1.second do
      post.release
    end

    assert_empty post.shares
  end

  test "a post beyond the first few in a minute is marked as not shared, saying why" do
    Post::Shareable::BURST_LIMIT.times { @blog.posts.create!(title: "Imported", content: "World") }

    share = @blog.posts.create!(title: "One too many", content: "World").shares.sole

    assert share.failed?
    assert_match "went live within a minute", share.error
  end

  test "a failed share doesn't count towards the limit" do
    Post::Shareable::BURST_LIMIT.times { @blog.posts.create!(title: "Imported", content: "World").shares.sole.update!(error: "Bluesky couldn't be reached.") }

    assert @blog.posts.create!(title: "Next", content: "World").shares.sole.pending?
  end

  test "a scheduled post moved to now is shared" do
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 3.days.from_now)

    post.update!(published_at: Time.current)

    assert post.shares.sole.pending?
  end

  test "a hidden post is shared when it is unhidden" do
    post = @blog.posts.create!(title: "Hidden", content: "World", hidden: true)

    post.update!(hidden: false)

    assert post.shares.sole.pending?
  end

  test "editing a live post doesn't share it again" do
    share = share_for(title: "A title", content: "Some words")
    share.cancel

    share.post.update!(title: "A new title")

    assert_equal [ share ], share.post.shares.reload.to_a
  end

  test "nothing is shared once the subscription has lapsed" do
    share = share_for(title: "A title", content: "Some words")
    @blog.user.subscription.destroy!
    Bluesky.any_instance.expects(:post).never

    Post::Share.find(share.id).deliver

    assert_not Post::Share.exists?(share.id)
  end

  test "the job delivers the share, and a second run does nothing" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.expects(:post).once.returns(SHARED_URL)

    2.times { Post::Share::DeliverJob.perform_now(share) }

    assert share.reload.delivered?
  end

  test "a share removed before its job runs is let go" do
    share = share_for(title: "A title", content: "Some words")
    Post::Share.where(id: share.id).delete_all

    assert_nothing_raised { Post::Share::DeliverJob.perform_now(share) }
  end

  test "sharing now queues the share and leaves the request free" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.expects(:post).never

    assert_enqueued_with(job: Post::Share::DeliverJob, args: [ share ]) do
      share.post.share_now
    end

    assert share.reload.due_at.past?
  end

  test "a share that never ran is treated as not shared" do
    share = share_for(title: "A title", content: "Some words")

    travel_to 20.minutes.from_now do
      assert share.stalled?
    end
  end

  test "delivering picks up a changed handle" do
    share = share_for(title: "A title", content: "Some words")
    stub_bluesky_account(handle: "joel.example.com")
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)

    share.deliver

    assert_equal "joel.example.com", @account.reload.handle
  end

  test "a colour photo keeps its colours" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(Vips::Image.black(40, 40).new_from_image([ 200, 30, 60 ]).copy(interpretation: :srgb).write_to_buffer(".png")), filename: "red.png", content_type: "image/png")
    share = share_for(content: ActionText::Attachment.from_attachable(blob).to_html)

    picture = Vips::Image.new_from_buffer(share.images.sole[:data], "")
    assert_equal 3, picture.bands
    assert_in_delta 200, picture.getpoint(5, 5).first, 3
  end

  test "a transparent picture is put on white" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(Vips::Image.black(40, 40).bandjoin([ 0, 0, 0 ]).copy(interpretation: :srgb).write_to_buffer(".png")), filename: "clear.png", content_type: "image/png")
    share = share_for(content: ActionText::Attachment.from_attachable(blob).to_html)

    assert_equal [ 255, 255, 255 ], Vips::Image.new_from_buffer(share.images.sole[:data], "").getpoint(5, 5).map(&:round)
  end

  test "nothing is shared without the sharing feature" do
    @blog.user.update!(features: [])

    assert_no_difference -> { Post::Share.count } do
      @blog.posts.create!(title: "Hello", content: "World")
    end
  end

  test "nothing is shared from a password protected blog" do
    @blog.update!(password: "open sesame")

    assert_no_difference -> { Post::Share.count } do
      @blog.posts.create!(content: "For members only")
    end
  end

  test "nothing is shared from a blog in the trash" do
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 1.hour.from_now)
    @blog.discard!

    travel_to 1.hour.from_now + 1.second do
      post.reload.release
    end

    assert_empty post.shares
  end

  test "a titled post is shared as its title with a link card" do
    share = share_for(title: "A title", content: "Some words")

    assert_equal "A title", share.text
    assert_equal "A title", share.card[:title]
    assert_match "joel.", share.card[:uri]
    assert_not share.card.key?(:image)
  end

  test "a card takes its picture from the post's first image" do
    share = share_for(title: "Stars", content: ActionText::Attachment.from_attachable(uploaded_image).to_html)

    assert_empty share.images
    assert_equal "image/jpeg", share.card[:image][:content_type]
    assert_operator share.card[:image][:data].bytesize, :<=, Bluesky::IMAGE_LIMIT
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

  test "a link ends where the text does" do
    share = share_for(content: '<p>Go <a href="https://example.com">hére </a></p>')

    assert_equal "Go hére", share.text
    assert_equal [ { from: 3, to: share.text.bytesize, uri: "https://example.com" } ], share.links
  end

  test "a link never reaches into the paragraph after it" do
    share = share_for(content: '<p>Go <a href="https://example.com">here<b> </b><i> </i> </a></p><p>était</p>')

    assert_equal "Go here\n\nétait", share.text
    assert_equal [ { from: 3, to: 7, uri: "https://example.com" } ], share.links
  end

  test "code keeps its line breaks" do
    share = share_for(content: "<pre>one\n  two</pre>")

    assert_equal "one\n  two", share.text
  end

  test "an untitled photo post is shared as the photo, without a link card" do
    share = share_for(content: ActionText::Attachment.from_attachable(uploaded_image, alt: "The night sky").to_html)

    image = share.images.sole
    assert_equal "", share.text
    assert_equal "The night sky", image[:alt]
    assert_operator image[:data].bytesize, :<=, Bluesky::IMAGE_LIMIT
    assert_nil share.card
  end

  test "a photo post with no words takes its text from the caption" do
    share = share_for(content: ActionText::Attachment.from_attachable(uploaded_image, caption: "Orion, last night").to_html)

    assert_equal "Orion, last night", share.text
    assert_equal 1, share.images.size
    assert_nil share.card
  end

  test "a photo post with words of its own leaves the caption out" do
    share = share_for(content: "<p>Clear skies.</p>#{ActionText::Attachment.from_attachable(uploaded_image, caption: "Orion, last night").to_html}")

    assert_equal "Clear skies.", share.text
  end

  test "an untitled post with more than photos links back to the post" do
    pdf = ActiveStorage::Blob.create_and_upload!(io: file_fixture("document.pdf").open, filename: "document.pdf", content_type: "application/pdf")
    share = share_for(content: "<p>The slides.</p>#{ActionText::Attachment.from_attachable(pdf).to_html}")

    assert_equal "The slides.", share.text
    assert_empty share.images
    assert share.card
  end

  test "an untitled post whose photo can't be read links back to the post" do
    blob = uploaded_image
    share = share_for(content: ActionText::Attachment.from_attachable(blob).to_html)
    blob.service.delete(blob.key)

    assert_empty share.images
    assert share.card
  end

  test "a long untitled post is cut at a word with an ellipsis and a link card" do
    share = share_for(content: "word " * 100)

    assert_operator share.text.length, :<=, 300
    assert share.text.end_with?("word…")
    assert share.card
  end

  test "a long title with no spaces is never cut inside an emoji" do
    share = share_for(title: "👨‍👩‍👧‍👦" * 60, content: "Family")

    assert_operator share.text.length, :<=, 300
    assert_equal "👨‍👩‍👧‍👦", share.text.grapheme_clusters[-2]
  end

  test "deliver posts under the share's own key with the post's tags and language" do
    share = share_for(title: "Un titre", content: "Quelques mots", locale: "fr", tags_string: "film, photography")
    Bluesky.any_instance.expects(:post).with(has_entries(key: Bluesky.record_key(share.created_at, share.id), text: "Un titre", tags: %w[ film photography ], language: "fr")).returns(SHARED_URL)

    share.deliver

    assert share.delivered?
    assert_equal SHARED_URL, share.url
  end

  test "deliver records what Bluesky said" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.stubs(:post).raises(Bluesky::Error, "Bluesky couldn't be reached. Try again in a few minutes.")

    share.deliver

    assert share.failed?
    assert_equal "Bluesky couldn't be reached. Try again in a few minutes.", share.error
  end

  test "deliver says when the app password has stopped working" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.stubs(:post).raises(Bluesky::Unauthorized)

    share.deliver

    assert_match "Connect the account again", share.error
    assert @account.reload.unauthorized?
  end

  test "deliver fails the share when something unexpected breaks" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.stubs(:post).raises(URI::InvalidURIError)

    assert_nothing_raised { share.deliver }

    assert share.failed?
  end

  test "deliver removes a share whose post is no longer live, so it is shared when it next goes live" do
    share = share_for(title: "A title", content: "Some words")
    post = share.post
    post.update!(published_at: 1.hour.from_now)
    Bluesky.any_instance.expects(:post).never

    share.deliver
    assert_empty post.shares.reload

    travel_to 1.hour.from_now + 1.second do
      post.release
    end
    assert post.shares.reload.sole.pending?
  end

  test "a cancelled share is not delivered, and the post is not shared by itself again" do
    share = share_for(title: "A title", content: "Some words")
    Bluesky.any_instance.expects(:post).never

    share.cancel
    share.deliver
    share.post.unpublish!
    share.post.publish!

    assert share.reload.cancelled?
    assert_equal [ share ], share.post.shares.reload.to_a
  end

  test "sharing now sends a cancelled share" do
    share = share_for(title: "A title", content: "Some words")
    share.cancel
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)

    perform_enqueued_jobs { share.post.share_now }

    assert share.reload.delivered?
  end

  test "sharing now retries a failed share" do
    share = share_for(title: "A title", content: "Some words")
    share.update!(error: "Bluesky couldn't be reached.")
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)

    perform_enqueued_jobs { share.post.share_now }

    assert share.reload.delivered?
  end

  test "sharing now does nothing for a post published over a fortnight ago" do
    post = @blog.posts.create!(title: "Old", content: "World", published_at: 15.days.ago)
    Bluesky.any_instance.expects(:post).never

    perform_enqueued_jobs { post.share_now }

    assert_empty post.shares
  end

  test "disconnecting keeps what was shared and forgets what wasn't" do
    delivered = share_for(title: "Shared", content: "Some words")
    delivered.update!(delivered_at: Time.current, url: SHARED_URL)
    pending = share_for(title: "Waiting", content: "Some words")

    @account.destroy!
    connect_bluesky(@blog)

    assert delivered.reload.delivered?
    assert_not Post::Share.exists?(pending.id)
    assert_no_difference -> { Post::Share.count } do
      delivered.post.share_now
    end
  end

  test "an account is known by its Bluesky identity, so a new handle doesn't break it" do
    assert_equal "did:plc:joel", @account.uid
    assert_equal "joel.bsky.social", @account.handle

    Bluesky.expects(:new).with(identifier: "did:plc:joel", app_password: APP_PASSWORD)
    @account.client
  end

  test "an account needs an app password, not a main password" do
    account = @blog.social_accounts.new(platform: :bluesky, handle: "joel.bsky.social", secret: "my main password")
    Bluesky.expects(:new).never

    assert_not account.valid?
    assert_match "isn't an app password", account.errors.full_messages.to_sentence
  end

  test "the app password is encrypted" do
    stored = Blog::SocialAccount.connection.select_value("SELECT secret FROM blog_social_accounts WHERE id = #{@account.id}")

    assert_not_includes stored, "abcd-efgh"
  end

  private
    def share_for(**attributes)
      @blog.posts.create!(**attributes).shares.sole
    end
end
