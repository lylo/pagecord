require "test_helper"
require "mocha/minitest"

class CancelPaddleSubscriptionJobTest < ActiveJob::TestCase
  test "a retry leaves Paddle alone once the cancellation is recorded" do
    subscription = subscriptions(:one)
    subscription.update!(cancelled_at: Time.current)
    PaddleApi.any_instance.expects(:get_subscription).never
    PaddleApi.any_instance.expects(:cancel_subscription).never

    CancelPaddleSubscriptionJob.perform_now(subscription)
  end
end
