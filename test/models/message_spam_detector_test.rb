require "test_helper"
require "mocha/minitest"

class MessageSpamDetectorTest < ActiveSupport::TestCase
  setup do
    @original_key = ENV["CLEANTALK_AUTH_KEY"]
    @original_detection = ENV["EMAIL_SPAM_DETECTION"]
    ENV["CLEANTALK_AUTH_KEY"] = "test_key"
    ENV["EMAIL_SPAM_DETECTION"] = "true"
    @detector = MessageSpamDetector.new(
      name: "Test User",
      email: "test@example.com",
      message: "Hello, I enjoyed your blog post!"
    )
  end

  teardown do
    ENV["CLEANTALK_AUTH_KEY"] = @original_key
    ENV["EMAIL_SPAM_DETECTION"] = @original_detection
  end

  test "detect returns spam when CleanTalk disallows" do
    CleanTalk.stubs(:check_message).returns({ "allow" => 0, "comment" => "Spam detected" })

    @detector.detect
    assert_equal :spam, @detector.result.status
    assert_equal "Spam detected", @detector.result.reason
    assert @detector.spam?
  end

  test "detect returns not_spam when CleanTalk allows" do
    CleanTalk.stubs(:check_message).returns({ "allow" => 1, "comment" => "Message is clean" })

    @detector.detect
    assert_equal :not_spam, @detector.result.status
    assert_equal "Message is clean", @detector.result.reason
    refute @detector.spam?
  end

  test "detect returns error on API error" do
    CleanTalk.stubs(:check_message).raises(StandardError.new("API Error"))

    @detector.detect
    assert_equal :error, @detector.result.status
    assert_equal "Detection error", @detector.result.reason
  end

  test "detect returns error when missing auth key" do
    ENV["CLEANTALK_AUTH_KEY"] = nil
    detector = MessageSpamDetector.new(name: "Test", email: "t@t.com", message: "Hi")

    detector.detect
    assert_equal :error, detector.result.status
    assert_equal "Missing CleanTalk auth key", detector.result.reason
  end

  test "fail-open: errors do not count as spam" do
    CleanTalk.stubs(:check_message).raises(StandardError.new("Timeout"))

    @detector.detect
    assert_equal :error, @detector.result.status
    refute @detector.spam?
  end

  test "passes the sender's address, browser, referrer and page_url to CleanTalk" do
    detector = MessageSpamDetector.new(
      name: "Test User",
      email: "test@example.com",
      message: "Hello!",
      ip: "1.2.3.4",
      page_url: "https://blog.example.com/hello",
      user_agent: "Mozilla/5.0",
      referrer: "https://blog.example.com/contact"
    )

    CleanTalk.expects(:check_message).with(
      email: "test@example.com",
      nickname: "Test User",
      message: "Hello!",
      ip: "1.2.3.4",
      page_url: "https://blog.example.com/hello",
      user_agent: "Mozilla/5.0",
      referrer: "https://blog.example.com/contact"
    ).returns({ "allow" => 1, "comment" => "Clean" })

    detector.detect
    assert_equal :not_spam, detector.result.status
  end

  test "skips detection when EMAIL_SPAM_DETECTION is not set" do
    ENV["EMAIL_SPAM_DETECTION"] = nil

    @detector.detect
    assert_equal :skipped, @detector.result.status
    refute @detector.spam?
  end
end
