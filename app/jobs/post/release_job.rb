class Post::ReleaseJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError

  def perform(post)
    post.release
  end
end
