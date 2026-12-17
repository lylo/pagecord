module Post::Shareable
  extend ActiveSupport::Concern

  SHARE_DELAY = 5.minutes
  SHARE_WINDOW = 1.day
  OFFER_WINDOW = 14.days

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
    return unless shareable? && published_at.after?(SHARE_WINDOW.ago)

    unshared_accounts.where(automatic: true).each { |account| shares.create!(social_account: account).deliver_later }
  end

  def share_now
    return unless share_offered?

    unshared_accounts.each { |account| shares.create!(social_account: account) }
    shares.undelivered.each(&:deliver_now)
  end

  private
    def unshared_accounts
      blog.social_accounts.where.not(platform: shares.select(:platform))
    end

    def just_published?
      published? && !scheduled? && (previously_new_record? || status_previously_changed?)
    end
end
