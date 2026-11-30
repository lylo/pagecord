require "test_helper"

class SendMarketingEmailsJobTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  setup do
    travel_to Time.current.utc.change(hour: 9, min: 30)
    @user = users(:unengaged)
    @user.update!(marketing_consent: true)
  end

  test "nudges a user a few days in with no posts" do
    @user.update!(created_at: 4.days.ago)

    assert_enqueued_email_with MarketingMailer, :writing_nudge, params: { user: @user } do
      SendMarketingEmailsJob.perform_now
    end

    assert @user.marketing_emails.writing_nudge.exists?
  end

  test "nudges a user whose only post is a few days old" do
    publish_post(created_at: 4.days.ago)

    assert_enqueued_email_with MarketingMailer, :writing_nudge, params: { user: @user } do
      SendMarketingEmailsJob.perform_now
    end
  end

  test "nudges each user only once" do
    @user.update!(created_at: 4.days.ago)
    SendMarketingEmailsJob.perform_now
    publish_post(created_at: 4.days.ago)

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end
  end

  test "waits for nine in the morning where the user is" do
    @user.update!(created_at: 4.days.ago, timezone: "Pacific/Honolulu")

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end

    travel 10.hours do
      assert_enqueued_emails(1) { SendMarketingEmailsJob.perform_now }
    end
  end

  test "skips an account more than a month old" do
    @user.update!(created_at: 2.months.ago)
    publish_post(created_at: 4.days.ago)

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end
  end

  test "skips a user who signed up yesterday" do
    @user.update!(created_at: 1.day.ago)

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end
  end

  test "skips a post published in the last three days" do
    @user.update!(created_at: 4.days.ago)
    publish_post(created_at: 1.day.ago)

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end
  end

  test "skips a user who has written a second post" do
    publish_post(created_at: 4.days.ago)
    publish_post(created_at: 1.day.ago)

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end
  end

  test "skips a user without marketing consent" do
    @user.update!(created_at: 4.days.ago, marketing_consent: false)

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end
  end

  test "skips subscribers" do
    @user.update!(created_at: 4.days.ago)
    Subscription.create!(user: @user, plan: "annual", next_billed_at: 1.year.from_now)

    assert_no_enqueued_emails do
      SendMarketingEmailsJob.perform_now
    end
  end

  private

    def publish_post(created_at:)
      @user.blog.posts.create!(title: "A post", content: "Hello", created_at: created_at)
    end
end
