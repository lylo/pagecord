module Post::Schedulable
  extend ActiveSupport::Concern

  included do
    scope :released, -> { where("published_at <= ?", Time.current) }

    after_commit :release_later, on: [ :create, :update ], if: :schedule_changed?
  end

  def scheduled?
    published_at.present? && published_at > Time.current
  end

  def release_later
    Post::ReleaseJob.set(wait_until: published_at).perform_later(self)
  end

  def release
    if published? && kept? && !scheduled?
      blog.touch
      syndicate
    end
  end

  private
    def schedule_changed?
      published? && scheduled? && (published_at_previously_changed? || status_previously_changed?)
    end
end
