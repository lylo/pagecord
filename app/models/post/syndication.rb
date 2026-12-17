class Post::Syndication < ApplicationRecord
  STALLED_AFTER = 10.minutes

  belongs_to :post
  belongs_to :target, class_name: "Blog::SyndicationTarget", optional: true

  before_validation { self.service ||= target&.service }
  before_create { self.due_at ||= Post::Syndicatable::SYNDICATION_DELAY.from_now }

  scope :delivered, -> { where.not(delivered_at: nil) }
  scope :undelivered, -> { where(delivered_at: nil) }
  scope :pending, -> { undelivered.where(error: nil, cancelled_at: nil) }
  scope :failed, -> { undelivered.where.not(error: nil) }

  def delivered?
    delivered_at?
  end

  def failed?
    !delivered? && error?
  end

  def cancelled?
    !delivered? && cancelled_at?
  end

  def pending?
    !delivered? && !failed? && !cancelled?
  end

  def stalled?
    pending? && due_at.before?(STALLED_AFTER.ago)
  end

  def deliver_later
    Post::Syndication::DeliverJob.set(wait_until: due_at).perform_later(self)
  end

  # A syndication that can't go out when its turn comes is removed, which leaves the post free to go later.
  def deliver
    with_lock do
      next unless pending?
      next destroy unless post.syndicatable? && target

      update!(url: target.publish(self), delivered_at: Time.current)
    end
  rescue ActiveRecord::RecordNotFound
    nil
  rescue Blog::SyndicationTarget::Unauthorized => e
    target.touch(:unauthorized_at)
    update!(error: e.message)
  rescue Blog::SyndicationTarget::Error => e
    update!(error: e.message)
  rescue StandardError => e
    Sentry.capture_exception(e)
    update!(error: "Something went wrong sharing this post. Try again in a few minutes.")
  end

  def expedite
    update!(due_at: Time.current, error: nil, cancelled_at: nil)
    deliver_later
  end

  def cancel
    update!(cancelled_at: Time.current, error: nil) unless delivered?
  end
end
