module Post::Shareable
  extend ActiveSupport::Concern

  SHARE_DELAY = 5.minutes
  SHARE_WINDOW = 1.day
  OFFER_WINDOW = 14.days
  BURST_LIMIT = 3

  included do
    has_many :shares, class_name: "Post::Share", dependent: :destroy

    after_commit :share, on: [ :create, :update ], if: :went_live?
  end

  def shareable?
    post? && kept? && published? && !scheduled? && !hidden? && blog.shares_posts?
  end

  def share_offered?
    shareable? && published_at.after?(OFFER_WINDOW.ago)
  end

  def share
    return unless shareable? && published_at.after?(SHARE_WINDOW.ago)

    unshared_accounts.where(automatic: true).each do |account|
      if account.recent_shares.count >= BURST_LIMIT
        start_share(account, error: "More than #{BURST_LIMIT} posts went live within a minute, so this one wasn't shared automatically.")
      else
        start_share(account)&.deliver_later
      end
    end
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

    def start_share(account, **attributes)
      shares.create!(social_account: account, **attributes)
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    def went_live?
      live? && (previously_new_record? || !was_live?)
    end

    def live?
      published? && !scheduled? && !hidden?
    end

    def was_live?
      status_previously_was == "published" && !hidden_previously_was && published_at_previously_was&.past?
    end
end
