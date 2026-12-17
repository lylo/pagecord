module Post::Shareable
  extend ActiveSupport::Concern

  SHARE_DELAY = 5.minutes
  SHARE_WINDOW = 1.day
  OFFER_WINDOW = 14.days
  HOURLY_LIMIT = 3

  included do
    has_many :shares, class_name: "Post::Share", dependent: :destroy

    after_commit :share, on: [ :create, :update ], if: :just_published?
  end

  def shareable?
    post? && kept? && published? && !scheduled? && !hidden? && blog.shares_posts?
  end

  def share_offered?
    shareable? && published_at.after?(OFFER_WINDOW.ago)
  end

  def share
    return unless shareable? && published_at.after?(SHARE_WINDOW.ago) && !hourly_limit_reached?

    unshared_accounts.where(automatic: true).each { |account| start_share(account)&.deliver_later }
  end

  def share_now
    return unless share_offered?

    unshared_accounts.each { |account| start_share(account) }
    shares.undelivered.each(&:expedite)
  end

  private
    def unshared_accounts
      blog.social_accounts.where.not(platform: shares.select(:platform))
    end

    def hourly_limit_reached?
      Post::Share.where(post: blog.posts, created_at: 1.hour.ago..).count >= HOURLY_LIMIT
    end

    def start_share(account)
      shares.create!(social_account: account)
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    def just_published?
      published? && !scheduled? && (previously_new_record? || status_previously_changed?)
    end
end
