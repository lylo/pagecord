require "test_helper"
require "mocha/minitest"

class SendContactMessageJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    @original_detection = ENV["EMAIL_SPAM_DETECTION"]
    @original_key = ENV["CLEANTALK_AUTH_KEY"]
    @blog = blogs(:joel)
    @contact_message = Blog::ContactMessage.create!(
      blog: @blog,
      name: "Test User",
      email: "sender@example.com",
      message: "Hello, this is a test message."
    )
  end

  teardown do
    ENV["EMAIL_SPAM_DETECTION"] = @original_detection
    ENV["CLEANTALK_AUTH_KEY"] = @original_key
  end

  test "sends email and deletes contact message" do
    assert_difference "Blog::ContactMessage.count", -1 do
      assert_emails 1 do
        SendContactMessageJob.perform_now(@contact_message.id)
      end
    end

    assert_nil Blog::ContactMessage.find_by(id: @contact_message.id)
  end

  test "does nothing if contact message not found" do
    @contact_message.destroy

    assert_no_difference "Blog::ContactMessage.count" do
      assert_emails 0 do
        SendContactMessageJob.perform_now(@contact_message.id)
      end
    end
  end

  test "blocks spam and destroys message without sending" do
    ENV["EMAIL_SPAM_DETECTION"] = "true"
    spam_result = MessageSpamDetector::Result.new(status: :spam, reason: "SEO solicitation")
    MessageSpamDetector.any_instance.stubs(:detect).returns(spam_result)
    MessageSpamDetector.any_instance.stubs(:result).returns(spam_result)
    MessageSpamDetector.any_instance.stubs(:spam?).returns(true)

    assert_difference "Blog::ContactMessage.count", -1 do
      assert_emails 0 do
        SendContactMessageJob.perform_now(@contact_message.id)
      end
    end
  end

  test "sends email on detection error (fail-open)" do
    ENV["EMAIL_SPAM_DETECTION"] = "true"
    error_result = MessageSpamDetector::Result.new(status: :error, reason: "Detection error")
    MessageSpamDetector.any_instance.stubs(:detect).returns(error_result)
    MessageSpamDetector.any_instance.stubs(:result).returns(error_result)
    MessageSpamDetector.any_instance.stubs(:spam?).returns(false)

    assert_emails 1 do
      SendContactMessageJob.perform_now(@contact_message.id)
    end
  end

  test "sends the submitter's address, browser and referrer to CleanTalk" do
    ENV["EMAIL_SPAM_DETECTION"] = "true"
    ENV["CLEANTALK_AUTH_KEY"] = "test_key"
    CleanTalk.expects(:check_message).with(has_entries(ip: "1.2.3.4", user_agent: "Mozilla/5.0", referrer: "https://blog.example.com/contact")).returns({ "allow" => 0 })

    SendContactMessageJob.perform_now(@contact_message.id, "1.2.3.4", "Mozilla/5.0", "https://blog.example.com/contact")

    assert_nil Blog::ContactMessage.find_by(id: @contact_message.id)
  end
end
