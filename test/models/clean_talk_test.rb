require "test_helper"
require "mocha/minitest"

class CleanTalkTest < ActiveSupport::TestCase
  test "sends check_message request and returns parsed response" do
    response_body = { "allow" => 1, "comment" => "Allowed" }.to_json
    stub_response = stub(server_error?: false, body: response_body)

    CleanTalk.expects(:post).with("/api2.0", body: {
      method_name: "check_message",
      auth_key: ENV["CLEANTALK_AUTH_KEY"],
      sender_email: "test@example.com",
      sender_nickname: "Test User",
      message: "Hello!",
      js_on: 1
    }.to_json, headers: { "Content-Type" => "application/json" }).returns(stub_response)

    result = CleanTalk.check_message(email: "test@example.com", nickname: "Test User", message: "Hello!")
    assert_equal 1, result["allow"]
    assert_equal "Allowed", result["comment"]
  end

  test "includes sender_info with the page, referrer and browser when provided" do
    response_body = { "allow" => 1, "comment" => "Allowed" }.to_json
    stub_response = stub(server_error?: false, body: response_body)

    CleanTalk.expects(:post).with("/api2.0", body: {
      method_name: "check_message",
      auth_key: ENV["CLEANTALK_AUTH_KEY"],
      sender_email: "test@example.com",
      sender_nickname: "Test User",
      message: "Hello!",
      js_on: 1,
      sender_info: { page_url: "https://blog.example.com/hello", REFFERRER: "https://blog.example.com/contact", USER_AGENT: "Mozilla/5.0" }.to_json
    }.to_json, headers: { "Content-Type" => "application/json" }).returns(stub_response)

    CleanTalk.check_message(email: "test@example.com", nickname: "Test User", message: "Hello!", page_url: "https://blog.example.com/hello", user_agent: "Mozilla/5.0", referrer: "https://blog.example.com/contact")
  end

  test "includes sender_ip when provided" do
    CleanTalk.expects(:post).with("/api2.0", body: {
      method_name: "check_message",
      auth_key: ENV["CLEANTALK_AUTH_KEY"],
      sender_email: "test@example.com",
      sender_nickname: "Test User",
      message: "Hello!",
      js_on: 1,
      sender_ip: "1.2.3.4"
    }.to_json, headers: { "Content-Type" => "application/json" }).returns(stub(server_error?: false, body: { "allow" => 1 }.to_json))

    CleanTalk.check_message(email: "test@example.com", nickname: "Test User", message: "Hello!", ip: "1.2.3.4")
  end

  test "sends check_newuser request with the sender's address, browser and JavaScript flag" do
    CleanTalk.expects(:post).with("/api2.0", body: {
      method_name: "check_newuser",
      auth_key: ENV["CLEANTALK_AUTH_KEY"],
      sender_email: "test@example.com",
      sender_ip: "1.2.3.4",
      sender_info: { REFFERRER: "https://example.com", USER_AGENT: "Mozilla/5.0" }.to_json,
      js_on: 1
    }.to_json, headers: { "Content-Type" => "application/json" }).returns(stub(server_error?: false, body: { "allow" => 0, "account_status" => 1 }.to_json))

    CleanTalk.check_newuser(email: "test@example.com", ip: "1.2.3.4", user_agent: "Mozilla/5.0", referrer: "https://example.com")
  end

  test "check_newuser raises when the account is not active" do
    CleanTalk.stubs(:post).returns(stub(server_error?: false, body: { "allow" => 1, "account_status" => 0 }.to_json))

    assert_raises(CleanTalk::NoVerdict) do
      CleanTalk.check_newuser(email: "test@example.com", ip: "1.2.3.4", user_agent: "Mozilla/5.0", referrer: nil)
    end
  end

  test "raises Unavailable when CleanTalk responds with a server error" do
    CleanTalk.stubs(:post).returns(stub(server_error?: true, code: 502, body: "<html><body>502 Bad Gateway</body></html>"))

    assert_raises(CleanTalk::Unavailable) do
      CleanTalk.check_newuser(email: "test@example.com", ip: "1.2.3.4", user_agent: "Mozilla/5.0", referrer: nil)
    end
  end

  test "raises on network error" do
    CleanTalk.expects(:post).raises(Net::ReadTimeout.new("timed out"))

    assert_raises(Net::ReadTimeout) do
      CleanTalk.check_message(email: "test@example.com", nickname: "Test", message: "Hi")
    end
  end
end
