require "test_helper"

class User::MarketingConsentTest < ActiveSupport::TestCase
  setup do
    @user = users(:vivian)
    @newsletter = blogs(:pagecord).email_subscribers
  end

  test "giving consent subscribes a verified user to the newsletter" do
    @user.update!(marketing_consent: true)

    assert @user.newsletter_subscriber.confirmed?
    assert_equal @user.email, @user.newsletter_subscriber.email
  end

  test "an unverified user is subscribed once verified" do
    user = users(:elliot)
    user.update!(marketing_consent: true)
    assert_nil user.newsletter_subscriber

    user.verify!
    assert user.reload.newsletter_subscriber
  end

  test "giving consent adopts an existing subscription at the same address" do
    existing = @newsletter.create!(email: @user.email)

    @user.update!(marketing_consent: true)

    assert_equal existing, @user.newsletter_subscriber
    assert existing.reload.confirmed?
  end

  test "withdrawing consent leaves the newsletter" do
    @user.update!(marketing_consent: true)
    @user.update!(marketing_consent: false)

    assert_not @newsletter.exists?(email: @user.email)
  end

  test "changing email moves the newsletter subscription" do
    @user.update!(marketing_consent: true)
    @user.update!(email: "new@example.com")

    assert_equal "new@example.com", @user.newsletter_subscriber.reload.email
    assert_not @newsletter.exists?(email: "vivian@pagecord.com")
  end

  test "leaving the newsletter withdraws consent" do
    @user.update!(marketing_consent: true)
    @user.newsletter_subscriber.destroy!

    assert_not @user.reload.marketing_consent?
  end

  test "a subscription someone else started at the user's address does not touch consent" do
    @user.update_columns(marketing_consent: true)
    @newsletter.create!(email: @user.email).destroy!

    assert @user.reload.marketing_consent?
  end
end
