require "test_helper"

class CancellationMailerTest < ActionMailer::TestCase
  test "subscriber_cancellation says when Premium and the custom domain stop" do
    user = users(:annie)
    user.subscription.update!(next_billed_at: Time.zone.parse("2027-03-12"))
    email = CancellationMailer.with(user: user).subscriber_cancellation

    [ email.html_part, email.text_part ].each do |part|
      body = part.body.to_s
      assert_match "12 March 2027", body
      assert_match "annie.blog", body
      assert_match "11 April 2027", body
    end
  end

  test "subscriber_cancellation says Premium has ended when the subscription stopped straight away" do
    user = users(:annie)
    user.subscription.update!(next_billed_at: 4.hours.ago)
    email = CancellationMailer.with(user: user).subscriber_cancellation

    [ email.html_part, email.text_part ].each do |part|
      body = part.body.to_s
      assert_match "Your Premium access ended on", body
      assert_no_match "You have Premium access until", body
    end
  end

  test "free_account_cancellation asks about the reason given" do
    user = users(:annie)
    user.cancellations.create!(kind: :account, reason: :moving_platform)
    email = CancellationMailer.with(user: user).free_account_cancellation

    [ email.html_part, email.text_part ].each do |part|
      assert_includes CGI.unescapeHTML(part.body.to_s), "You mentioned you were moving to another platform. I'd love to know where you're heading"
    end
  end

  test "subscriber_cancellation thanks them for a note rather than asking again" do
    user = users(:annie)
    user.cancellations.create!(kind: :subscription, reason: :missing_feature, feedback: "Footnotes")
    body = CGI.unescapeHTML(CancellationMailer.with(user: user).subscriber_cancellation.text_part.body.to_s)

    assert_includes body, "You mentioned Pagecord was missing a feature you need. Thanks for the note you left when you cancelled"
    assert_not_includes body, "which one"
    assert_includes body, "your first month back is on me"
  end
end
