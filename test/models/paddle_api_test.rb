require "test_helper"
require "mocha/minitest"

class PaddleApiTest < ActiveSupport::TestCase
  test "a cancellation Paddle refuses raises" do
    HTTParty.stubs(:post).returns(stub(body: { error: { code: "subscription_locked_pending_changes", detail: "Pending changes" } }.to_json))

    error = assert_raises(PaddleApi::Error) { PaddleApi.new.cancel_subscription("sub_123", effective_from: "immediately") }
    assert_match "subscription_locked_pending_changes", error.message
  end

  test "a cancellation that times out raises" do
    HTTParty.stubs(:post).raises(Net::ReadTimeout)

    assert_raises(PaddleApi::Error) { PaddleApi.new.cancel_subscription("sub_123", effective_from: "immediately") }
  end

  test "a cancellation tells Paddle when to take effect and returns its response" do
    HTTParty.expects(:post).with { |_, options| JSON.parse(options[:body]) == { "effective_from" => "immediately" } }
      .returns(stub(body: { data: { id: "sub_123" } }.to_json))

    assert_equal "sub_123", PaddleApi.new.cancel_subscription("sub_123", effective_from: "immediately").dig("data", "id")
  end

  test "a subscription Paddle cannot find raises" do
    HTTParty.stubs(:get).returns(stub(body: { error: { code: "not_found", detail: "Entity not found" } }.to_json))

    assert_raises(PaddleApi::Error) { PaddleApi.new.get_subscription("sub_123", include: "next_transaction") }
  end
end
