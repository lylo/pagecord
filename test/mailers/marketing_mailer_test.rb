require "test_helper"

class MarketingMailerTest < ActionMailer::TestCase
  setup do
    @user = users(:vivian)
    @user.update!(marketing_consent: true)
  end

  test "carries a one-click unsubscribe" do
    email = MarketingMailer.with(user: @user).no_content_follow_up

    assert_emails(1) { email.deliver_now }
    assert_equal "List-Unsubscribe=One-Click", email["List-Unsubscribe-Post"].value
    assert_match %r{/unsubscribe/}, email["List-Unsubscribe"].value
    assert_match %r{/unsubscribe/}, email.text_part.body.to_s
  end

  test "is not delivered without marketing consent" do
    @user.update!(marketing_consent: false)

    assert_no_emails { MarketingMailer.with(user: @user).no_content_follow_up.deliver_now }
  end
end
