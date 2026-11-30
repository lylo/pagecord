require "test_helper"

class MarketingMailerTest < ActionMailer::TestCase
  setup do
    @user = users(:vivian)
    @user.update!(marketing_consent: true)
  end

  test "writing nudge carries a one-click unsubscribe" do
    email = MarketingMailer.with(user: @user).writing_nudge

    assert_emails(1) { email.deliver_now }
    assert_equal "List-Unsubscribe=One-Click", email["List-Unsubscribe-Post"].value
    assert_match %r{/marketing_emails/.+/unsubscribe}, email["List-Unsubscribe"].value
    assert_includes email.text_part.body.to_s, @user.blog.delivery_email.sub("@", "+draft@")
  end

  test "writing nudge asks for a first post until there is one" do
    assert_equal "What to write next", MarketingMailer.with(user: @user).writing_nudge.subject

    @user.blog.posts.destroy_all
    assert_equal "Ideas for your first post", MarketingMailer.with(user: @user).writing_nudge.subject
  end

  test "writing nudge suggests an About page only to a blog without pages" do
    @user.blog.pages.destroy_all
    assert_includes MarketingMailer.with(user: @user).writing_nudge.text_part.body.to_s, "About page"

    @user.blog.pages.create!(title: "About", content: "Me")
    assert_not_includes MarketingMailer.with(user: @user).writing_nudge.text_part.body.to_s, "About page"
  end

  test "is not delivered without marketing consent" do
    @user.update!(marketing_consent: false)

    assert_no_emails { MarketingMailer.with(user: @user).writing_nudge.deliver_now }
  end
end
