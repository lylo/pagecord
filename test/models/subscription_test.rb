require "test_helper"

class SubscriptionTest < ActiveSupport::TestCase
  def setup
    @subscription = Subscription.new(
      cancelled_at: nil,
      next_billed_at: 1.month.from_now,
      plan: :annual
    )
  end

  test "should be subscribed" do
    assert users(:joel).subscribed?
  end

  test "should not be subscribed" do
    assert_not users(:vivian).subscribed?
  end

  test "should be priced at $39 for annual" do
    assert_equal "39", Subscription.price
    assert_equal "39", Subscription.price(:annual)
  end

  test "should be priced at $4 for monthly" do
    assert_equal "4", Subscription.price(:monthly)
  end

  test "should be priced at $75 for supporter" do
    assert_equal "75", Subscription.price(:supporter)
  end

  test "plan_from_price_id maps each plan's price id back to its plan" do
    assert_equal "monthly", Subscription.plan_from_price_id(Subscription.price_id(:monthly))
    assert_equal "annual", Subscription.plan_from_price_id(Subscription.price_id(:annual))
    assert_equal "supporter", Subscription.plan_from_price_id(Subscription.price_id(:supporter))
  end

  test "known_price? covers the current plan prices and any price a subscription is on" do
    assert Subscription.known_price?(Subscription.price_id(:annual))
    assert Subscription.known_price?(subscriptions(:one).paddle_price_id)
    assert_not Subscription.known_price?("pri_unknown")
  end

  test "plan_from_price_id falls back to annual for unknown price id" do
    assert_equal "annual", Subscription.plan_from_price_id("pri_unknown")
  end

  test "active? should return true if not cancelled and not lapsed" do
    assert @subscription.active?
  end

  test "active? should return true if cancelled but not lapsed" do
    @subscription.cancelled_at = Time.current
    assert @subscription.active?
  end

  test "active? should return false if lapsed" do
    @subscription.next_billed_at = 1.month.ago
    assert_not @subscription.active?
  end

  test "lapsed? should return true if next_billed_at is in the past" do
    @subscription.next_billed_at = 1.month.ago
    assert @subscription.lapsed?
  end

  test "lapsed? should return false if next_billed_at is in the future" do
    @subscription.next_billed_at = 1.month.from_now
    assert_not @subscription.lapsed?
  end

  test "lapsed? should return false if next_billed_at is nil" do
    @subscription.next_billed_at = nil
    assert_not @subscription.lapsed?
  end

  test "active? should return false if cancelled and lapsed" do
    @subscription.cancelled_at = Time.current
    @subscription.next_billed_at = 1.month.ago
    assert_not @subscription.active?
  end

  test "active_paid scope should include annual subscriptions" do
    subscription = subscriptions(:one)
    assert_includes Subscription.active_paid, subscription
  end

  test "active_paid scope should not include complimentary subscriptions" do
    subscription = subscriptions(:one)
    subscription.update!(plan: :complimentary)
    assert_not_includes Subscription.active_paid, subscription
  end

  test "comped scope should return complimentary subscriptions" do
    subscription = subscriptions(:one)
    subscription.update!(plan: :complimentary)
    assert_includes Subscription.comped, subscription
  end

  test "the price is what Paddle will charge at the next renewal" do
    subscription = subscriptions(:one)
    stub_paddle_subscription(
      next_transaction: { details: { totals: { grand_total: "1950" } } },
      recurring_transaction_details: { totals: { total: "3900" } }
    )

    subscription.refresh_unit_price

    assert_equal 1950, subscription.reload.unit_price
  end

  test "the price is Paddle's recurring total once a cancellation is scheduled" do
    subscription = subscriptions(:one)
    stub_paddle_subscription(next_transaction: nil, recurring_transaction_details: { totals: { total: "4246" } })

    subscription.refresh_unit_price

    assert_equal 4246, subscription.reload.unit_price
  end

  test "a next charge of nothing does not become the price" do
    subscription = subscriptions(:one)
    stub_paddle_subscription(
      next_transaction: { details: { totals: { grand_total: "0" } } },
      recurring_transaction_details: { totals: { total: "3900" } }
    )

    subscription.refresh_unit_price

    assert_equal 3900, subscription.reload.unit_price
  end

  test "the price is kept when Paddle offers no charge" do
    subscription = subscriptions(:one)
    stub_paddle_subscription(next_transaction: nil, recurring_transaction_details: nil)

    assert_no_changes -> { subscription.reload.unit_price } do
      subscription.refresh_unit_price
    end
  end

  test "cancelling ends a subscription Paddle reports as past due, whatever status is stored" do
    subscription = subscriptions(:one)
    ended_at = 1.second.ago.change(usec: 0)
    stub_paddle_subscription(status: "past_due")
    PaddleApi.any_instance.expects(:cancel_subscription)
      .with(subscription.paddle_subscription_id, effective_from: "immediately")
      .returns({ "data" => { "status" => "canceled", "canceled_at" => ended_at.iso8601 } })

    subscription.cancel!

    assert subscription.cancelled?
    assert_equal ended_at, subscription.next_billed_at
    assert_equal "canceled", subscription.paddle_status
    assert_not subscription.user.subscribed?
  end

  test "cancelling keeps the paid period when Paddle reports a stored past-due subscription as active" do
    subscription = subscriptions(:one)
    subscription.update!(paddle_status: "past_due")
    stub_paddle_subscription(status: "active")
    PaddleApi.any_instance.expects(:cancel_subscription)
      .with(subscription.paddle_subscription_id, effective_from: "next_billing_period")
      .returns({ "data" => { "status" => "active", "canceled_at" => nil } })

    assert_no_changes -> { subscription.next_billed_at } do
      subscription.cancel!
    end

    assert subscription.cancelled?
    assert_not subscription.past_due?
    assert subscription.user.subscribed?
  end

  private

    def stub_paddle_subscription(data)
      PaddleApi.any_instance.stubs(:get_subscription).returns({ "data" => data.deep_stringify_keys })
    end
end
