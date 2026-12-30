require "test_helper"
require "mocha/minitest"

class App::Settings::Subscriptions::CancellationsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest
  include ActiveJob::TestHelper

  setup do
    @user = users(:joel)
    login_as @user
    @params = { cancellation: { reason: "too_expensive", feedback: "Money is tight" } }
  end

  test "should get the cancellation confirmation" do
    get new_app_settings_subscriptions_cancellation_path
    assert_response :success
  end

  test "the confirmation says a past-due subscription ends straight away" do
    @user.subscription.update!(paddle_status: "past_due")

    get new_app_settings_subscriptions_cancellation_path

    assert_select "p", text: /will end as soon as you cancel/
    assert_select "p", text: /you will stay on Pagecord Premium until/, count: 0
  end

  test "cancelling after a failed renewal ends Premium and says so" do
    paddle_cancels "past_due", status: "canceled", canceled_at: 1.second.ago.iso8601

    post app_settings_subscriptions_cancellation_url, params: @params

    assert_redirected_to app_settings_path
    assert_match "you won't be charged", flash[:notice]
    assert_not @user.reload.subscribed?
  end

  test "should cancel subscription and schedule cancellation email" do
    paddle_cancels "active"

    assert_enqueued_with(job: SendCancellationEmailJob, args: [ @user.id, { subscriber: true } ]) do
      post app_settings_subscriptions_cancellation_url, params: @params
    end

    assert_redirected_to app_settings_path
    assert_equal "Your subscription has been cancelled. You'll keep access until the end of your current billing period.", flash[:notice]
    assert @user.subscription.reload.cancelled?
    assert Cancellation.last.subscription?
    assert Cancellation.last.too_expensive?
    assert_equal "Money is tight", Cancellation.last.feedback
  end

  test "should cancel subscription without a reason" do
    paddle_cancels "active"

    assert_difference "Cancellation.count" do
      post app_settings_subscriptions_cancellation_url, params: { cancellation: { feedback: "" } }
    end

    assert_redirected_to app_settings_path
    assert @user.subscription.reload.cancelled?
    assert_nil Cancellation.last.reason
  end

  test "the reason is optional on the cancellation form" do
    get new_app_settings_subscriptions_cancellation_path

    assert_select "legend", text: /optional/
    assert_select "input[type=radio][required]", count: 0
  end

  test "should log the cancellation with the price they were paying" do
    paddle_cancels "active"

    io = StringIO.new
    previous = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(io)
    post app_settings_subscriptions_cancellation_url, params: @params
    Rails.logger = previous

    line = io.string[/\[billing\].*/]
    assert_includes line, "event=cancel_requested"
    assert_includes line, "blog=#{@user.blog.subdomain}"
    assert_includes line, "amount=#{@user.subscription.unit_price}"
    assert_includes line, "source=app"
    assert_includes line, "cancel_reason=too_expensive"
    assert_includes line, "feedback=Money%20is%20tight"
    assert @user.subscription.reload.cancelled?
  end

  test "cancelling an already cancelled subscription does nothing" do
    @user.subscription.update!(cancelled_at: 1.day.ago)
    PaddleApi.any_instance.expects(:cancel_subscription).never

    assert_no_difference "Cancellation.count" do
      post app_settings_subscriptions_cancellation_url, params: @params
    end

    assert_redirected_to app_settings_path
  end

  test "a cancellation Paddle refuses sends them back to try again" do
    paddle_cancels "active"
    PaddleApi.any_instance.stubs(:cancel_subscription).raises(PaddleApi::Error, "boom")

    assert_no_enqueued_jobs(only: SendCancellationEmailJob) do
      post app_settings_subscriptions_cancellation_url, params: @params
    end

    assert_redirected_to new_app_settings_subscriptions_cancellation_path
    assert_match "couldn't cancel", flash[:error]
    assert_not @user.subscription.reload.cancelled?
  end

  private

    def paddle_cancels(status, cancelled = {})
      PaddleApi.any_instance.stubs(:get_subscription).returns({ "data" => { "status" => status } })
      PaddleApi.any_instance.stubs(:cancel_subscription).returns({ "data" => { "status" => status }.merge(cancelled.stringify_keys) })
    end
end
