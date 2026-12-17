require "test_helper"

class Post::SyndicationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include BlueskyStubs

  setup do
    @blog = blogs(:joel)
    @target = connect_bluesky(@blog)
  end

  test "publishing a post queues a syndication five minutes later" do
    assert_enqueued_with(job: Post::Syndication::DeliverJob, at: 5.minutes.from_now) do
      freeze_time { @blog.posts.create!(title: "Hello", content: "World") }
    end

    assert Post.last.syndications.sole.pending?
  end

  test "a post is shared once however often it is published" do
    post = @blog.posts.create!(title: "Hello", content: "World")
    post.unpublish!

    assert_no_difference "Post::Syndication.count" do
      post.publish!
    end
  end

  test "a draft, a page, a hidden post and a backdated post are not shared" do
    assert_no_difference "Post::Syndication.count" do
      @blog.posts.create!(title: "Draft", content: "World", status: :draft)
      @blog.pages.create!(title: "Page", content: "World", is_page: true)
      @blog.posts.create!(title: "Hidden", content: "World", hidden: true)
      @blog.posts.create!(title: "Old", content: "World", published_at: 2.days.ago)
    end
  end

  test "a scheduled post is shared when it is released" do
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 1.hour.from_now)
    assert_empty post.syndications

    travel_to 1.hour.from_now + 1.second do
      post.release
    end

    assert post.syndications.sole.pending?
  end

  test "an account set to manual shares nothing by itself, only when asked" do
    @target.update!(automatic: false)
    post = @blog.posts.create!(title: "Hello", content: "World")
    assert_empty post.syndications

    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)
    perform_enqueued_jobs { post.syndicate_now }

    assert post.syndications.sole.delivered?
  end

  test "switching to manual cancels what was waiting to go" do
    syndication = syndication_for(title: "A title", content: "Some words")

    @target.update!(automatic: false)

    assert syndication.reload.cancelled?
  end

  test "a manual account shares nothing when a scheduled post is released" do
    @target.update!(automatic: false)
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 1.hour.from_now)

    travel_to 1.hour.from_now + 1.second do
      post.release
    end

    assert_empty post.syndications
  end

  test "a post beyond the first few in a minute is marked as not shared, saying why" do
    Post::Syndicatable::BURST_LIMIT.times { @blog.posts.create!(title: "Imported", content: "World") }

    syndication = @blog.posts.create!(title: "One too many", content: "World").syndications.sole

    assert syndication.failed?
    assert_match "Too many posts were shared at once", syndication.error
  end

  test "a failed syndication doesn't count towards the limit" do
    Post::Syndicatable::BURST_LIMIT.times { @blog.posts.create!(title: "Imported", content: "World").syndications.sole.update!(error: "Bluesky couldn't be reached.") }

    assert @blog.posts.create!(title: "Next", content: "World").syndications.sole.pending?
  end

  test "a scheduled post moved to now is shared" do
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 3.days.from_now)

    post.update!(published_at: Time.current)

    assert post.syndications.sole.pending?
  end

  test "a hidden post is shared when it is unhidden" do
    post = @blog.posts.create!(title: "Hidden", content: "World", hidden: true)

    post.update!(hidden: false)

    assert post.syndications.sole.pending?
  end

  test "editing a live post doesn't syndicate it again" do
    syndication = syndication_for(title: "A title", content: "Some words")
    syndication.cancel

    syndication.post.update!(title: "A new title")

    assert_equal [ syndication ], syndication.post.syndications.reload.to_a
  end

  test "nothing is shared once the subscription has lapsed" do
    syndication = syndication_for(title: "A title", content: "Some words")
    @blog.user.subscription.destroy!
    Bluesky.any_instance.expects(:post).never

    Post::Syndication.find(syndication.id).deliver

    assert_not Post::Syndication.exists?(syndication.id)
  end

  test "the job delivers the syndication, and a second run does nothing" do
    syndication = syndication_for(title: "A title", content: "Some words")
    Bluesky.any_instance.expects(:post).once.returns(SHARED_URL)

    2.times { Post::Syndication::DeliverJob.perform_now(syndication) }

    assert syndication.reload.delivered?
  end

  test "a syndication removed before its job runs is let go" do
    syndication = syndication_for(title: "A title", content: "Some words")
    Post::Syndication.where(id: syndication.id).delete_all

    assert_nothing_raised { Post::Syndication::DeliverJob.perform_now(syndication) }
  end

  test "syndicating now queues the syndication and leaves the request free" do
    syndication = syndication_for(title: "A title", content: "Some words")
    Bluesky.any_instance.expects(:post).never

    assert_enqueued_with(job: Post::Syndication::DeliverJob, args: [ syndication ]) do
      syndication.post.syndicate_now
    end

    assert syndication.reload.due_at.past?
  end

  test "a syndication that never ran is treated as not shared" do
    syndication = syndication_for(title: "A title", content: "Some words")

    travel_to 20.minutes.from_now do
      assert syndication.stalled?
    end
  end

  test "delivering picks up a changed handle" do
    syndication = syndication_for(title: "A title", content: "Some words")
    stub_bluesky_account(handle: "joel.example.com")
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)

    syndication.deliver

    assert_equal "joel.example.com", @target.reload.handle
  end

  test "nothing is shared without the syndication feature" do
    @blog.user.update!(features: [])

    assert_no_difference -> { Post::Syndication.count } do
      @blog.posts.create!(title: "Hello", content: "World")
    end
  end

  test "nothing is shared from a password protected blog" do
    @blog.update!(password: "open sesame")

    assert_no_difference -> { Post::Syndication.count } do
      @blog.posts.create!(content: "For members only")
    end
  end

  test "nothing is shared from a blog in the trash" do
    post = @blog.posts.create!(title: "Later", content: "World", published_at: 1.hour.from_now)
    @blog.discard!

    travel_to 1.hour.from_now + 1.second do
      post.reload.release
    end

    assert_empty post.syndications
  end

  test "deliver posts under the syndication's own key with the post's tags and language" do
    syndication = syndication_for(title: "Un titre", content: "Quelques mots", locale: "fr", tags_string: "film, photography")
    Bluesky.any_instance.expects(:post).with(has_entries(key: Bluesky.record_key(syndication.created_at, syndication.id), text: "Un titre", tags: %w[ film photography ], language: "fr")).returns(SHARED_URL)

    syndication.deliver

    assert syndication.delivered?
    assert_equal SHARED_URL, syndication.url
  end

  test "deliver records what Bluesky said" do
    syndication = syndication_for(title: "A title", content: "Some words")
    Bluesky.any_instance.stubs(:post).raises(Bluesky::Error, "Bluesky couldn't be reached. Try again in a few minutes.")

    syndication.deliver

    assert syndication.failed?
    assert_equal "Bluesky couldn't be reached. Try again in a few minutes.", syndication.error
  end

  test "deliver says when the app password has stopped working" do
    syndication = syndication_for(title: "A title", content: "Some words")
    Bluesky.any_instance.stubs(:post).raises(Bluesky::Unauthorized)

    syndication.deliver

    assert_match "Connect the account again", syndication.error
    assert @target.reload.unauthorized?
  end

  test "deliver fails the syndication when something unexpected breaks" do
    syndication = syndication_for(title: "A title", content: "Some words")
    Bluesky.any_instance.stubs(:post).raises(URI::InvalidURIError)

    assert_nothing_raised { syndication.deliver }

    assert syndication.failed?
  end

  test "deliver fails the syndication when the database refuses what it recorded" do
    syndication = @blog.posts.create!(title: "Hello", content: "World").syndications.sole
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)
    Blog::SyndicationTarget::Bluesky.any_instance.stubs(:update_columns).raises(ActiveRecord::StatementInvalid)

    syndication.deliver

    assert syndication.reload.failed?
  end

  test "deliver keeps the handle when Bluesky gives none" do
    syndication = @blog.posts.create!(title: "Hello", content: "World").syndications.sole
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)
    Bluesky.any_instance.stubs(:handle).returns(nil)

    syndication.deliver

    assert syndication.reload.delivered?
    assert_equal "joel.bsky.social", syndication.target.reload.handle
  end

  test "deliver removes a syndication whose post is no longer live, so it is shared when it next goes live" do
    syndication = syndication_for(title: "A title", content: "Some words")
    post = syndication.post
    post.update!(published_at: 1.hour.from_now)
    Bluesky.any_instance.expects(:post).never

    syndication.deliver
    assert_empty post.syndications.reload

    travel_to 1.hour.from_now + 1.second do
      post.release
    end
    assert post.syndications.reload.sole.pending?
  end

  test "a cancelled syndication is not delivered, and the post is not shared by itself again" do
    syndication = syndication_for(title: "A title", content: "Some words")
    Bluesky.any_instance.expects(:post).never

    syndication.cancel
    syndication.deliver
    syndication.post.unpublish!
    syndication.post.publish!

    assert syndication.reload.cancelled?
    assert_equal [ syndication ], syndication.post.syndications.reload.to_a
  end

  test "syndicating now sends a cancelled syndication" do
    syndication = syndication_for(title: "A title", content: "Some words")
    syndication.cancel
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)

    perform_enqueued_jobs { syndication.post.syndicate_now }

    assert syndication.reload.delivered?
  end

  test "syndicating now retries a failed syndication" do
    syndication = syndication_for(title: "A title", content: "Some words")
    syndication.update!(error: "Bluesky couldn't be reached.")
    Bluesky.any_instance.stubs(:post).returns(SHARED_URL)

    perform_enqueued_jobs { syndication.post.syndicate_now }

    assert syndication.reload.delivered?
  end

  test "syndicating now does nothing for a post published over a fortnight ago" do
    post = @blog.posts.create!(title: "Old", content: "World", published_at: 15.days.ago)
    Bluesky.any_instance.expects(:post).never

    perform_enqueued_jobs { post.syndicate_now }

    assert_empty post.syndications
  end

  test "disconnecting keeps what was shared and forgets what wasn't" do
    delivered = syndication_for(title: "Shared", content: "Some words")
    delivered.update!(delivered_at: Time.current, url: SHARED_URL)
    pending = syndication_for(title: "Waiting", content: "Some words")

    @target.destroy!
    connect_bluesky(@blog)

    assert delivered.reload.delivered?
    assert_not Post::Syndication.exists?(pending.id)
    assert_no_difference -> { Post::Syndication.count } do
      delivered.post.syndicate_now
    end
  end

  private
    def syndication_for(**attributes)
      @blog.posts.create!(**attributes).syndications.sole
    end
end
