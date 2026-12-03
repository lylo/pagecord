class BlogReviewDigestJob < ApplicationJob
  queue_as :default

  def perform
    waiting = Blog.awaiting_review
    AdminMailer.blog_review_digest(waiting.count).deliver_later if waiting.where(created_at: ..3.days.ago).exists?
  end
end
