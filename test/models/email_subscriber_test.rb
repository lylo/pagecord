require "test_helper"

class EmailSubscriberTest < ActiveSupport::TestCase
  test "should generate a token on create" do
    subscriber = blogs(:joel).email_subscribers.create(email: "new@example.com")
    assert_match(/\A\h{32}\z/, subscriber.token)
  end

  test "a country that is not a two letter code is dropped" do
    subscriber = EmailSubscriber.new(country: '=HYPERLINK("https://example.com")')

    assert_nil subscriber.country
    assert_equal "GB", EmailSubscriber.new(country: "GB").country
  end

  test "the export keeps a spreadsheet from reading a cell as a formula" do
    blog = blogs(:joel)
    blog.email_subscribers.create!(email: "=sum@example.com")

    assert_includes blog.email_subscribers.to_csv, "'=sum@example.com"
  end

  test "should be unique for a given blog" do
    blog = blogs(:joel)

    assert_raises(ActiveRecord::RecordInvalid) do
      blog.email_subscribers.create!(email: blog.email_subscribers.first.email)
    end

    assert_difference("EmailSubscriber.count", 1) do
      blogs(:vivian).email_subscribers.create!(email: blog.email_subscribers.first.email)
    end
  end
end
