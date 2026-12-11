class CancelPaddleSubscriptionJob < ApplicationJob
  queue_as :default

  def perform(subscription)
    subscription.cancel! unless subscription.cancelled?
  end
end
