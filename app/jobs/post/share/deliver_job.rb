class Post::Share::DeliverJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError

  def perform(share)
    share.deliver
  end
end
