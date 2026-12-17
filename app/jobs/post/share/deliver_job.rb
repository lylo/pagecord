class Post::Share::DeliverJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError, ActiveRecord::RecordNotFound

  def perform(share)
    share.deliver
  end
end
