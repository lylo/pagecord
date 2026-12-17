class Post::Syndication::DeliverJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError, ActiveRecord::RecordNotFound

  def perform(syndication)
    syndication.deliver
  end
end
