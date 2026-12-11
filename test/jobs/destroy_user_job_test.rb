require "test_helper"
require "mocha/minitest"

class DestroyUserJobTest < ActiveJob::TestCase
  def setup
    @user = users(:elliot)
  end

  test "should discard the user" do
    DestroyUserJob.perform_now(@user.id)

    assert @user.reload.discarded?
  end

  test "should touch all kept blogs when discarding user" do
    user = users(:joel)
    second_blog = blogs(:joel_notes)
    old_time = 2.days.ago
    user.blogs.update_all(updated_at: old_time)

    DestroyUserJob.perform_now(user.id)

    assert_operator user.blog.reload.updated_at, :>, old_time
    assert_operator second_blog.reload.updated_at, :>, old_time
  end

  test "cancels a paid subscription in Paddle in a job of its own" do
    user = users(:joel)

    assert_enqueued_with(job: CancelPaddleSubscriptionJob, args: [ user.subscription ]) do
      DestroyUserJob.perform_now(user.id)
    end
  end

  test "the job it queues cancels the subscription" do
    user = users(:joel)
    PaddleApi.any_instance.stubs(:get_subscription).returns({ "data" => { "status" => "active" } })
    PaddleApi.any_instance.stubs(:cancel_subscription).returns({ "data" => { "status" => "active" } })

    perform_enqueued_jobs(only: CancelPaddleSubscriptionJob) do
      DestroyUserJob.perform_now(user.id)
    end

    assert user.subscription.reload.cancelled?
  end

  test "leaves a subscription that is already cancelled alone" do
    user = users(:joel)
    user.subscription.update!(cancelled_at: Time.current)

    assert_no_enqueued_jobs(only: CancelPaddleSubscriptionJob) do
      DestroyUserJob.perform_now(user.id)
    end
  end

  test "should not remove from marketing automation" do
    assert_no_difference("EmailSubscriber.count") do
      assert_no_enqueued_jobs(only: MarketingAutomation::DeleteContactJob) do
        DestroyUserJob.perform_now(@user.id)
      end
    end
  end

  test "should remove from marketing automation if spam flag is set" do
    # subscribe the user to the pagecord blog
    pagecord = blogs(:pagecord)
    pagecord.email_subscribers.create!(email: @user.email)

    assert_difference("EmailSubscriber.count", -1) do
      perform_enqueued_jobs do
        DestroyUserJob.perform_now(@user.id, reason: :spam)
      end
    end
  end

  test "records a tombstone naming why the account went" do
    assert_difference -> { AccountTombstone.count }, 1 do
      DestroyUserJob.perform_now(@user.id, reason: :spam)
    end

    assert AccountTombstone.last.spam?
  end

  test "treats a deletion with no options as the user's own" do
    DestroyUserJob.perform_now(@user.id)

    assert AccountTombstone.last.user_deleted?
  end

  test "a retry cannot write a second tombstone" do
    DestroyUserJob.perform_now(@user.id, reason: :spam)

    assert_no_difference -> { AccountTombstone.count } do
      assert_raises(Discard::RecordNotDiscarded) do
        DestroyUserJob.perform_now(@user.id, reason: :spam)
      end
    end
  end

  test "logs a self-serve deletion with the blog, whether they were paying and why they left" do
    user = users(:joel)
    user.cancellations.create!(kind: :account, reason: :moving_platform, feedback: "Found somewhere else")

    line = billing_line { DestroyUserJob.perform_now(user.id) }

    assert_includes line, "blog=#{user.blog.subdomain}"
    assert_includes line, "paid=true"
    assert_includes line, "reason=user_deleted"
    assert_includes line, "cancel_reason=moving_platform"
    assert_includes line, "feedback=Found%20somewhere%20else"
  end

  test "logs a free user's deletion with no plan or amount" do
    user = users(:vivian)

    line = billing_line { DestroyUserJob.perform_now(user.id) }

    assert_includes line, "paid=false"
    assert_includes line, "blog=#{user.blog.subdomain}"
    assert_no_match(/amount=/, line)
  end

  private

    def billing_line
      io = StringIO.new
      previous = Rails.logger
      Rails.logger = ActiveSupport::Logger.new(io)
      yield
      io.string[/\[billing\] event=account_deleted.*/]
    ensure
      Rails.logger = previous
    end
end
