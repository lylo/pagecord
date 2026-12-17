# Posting copies of a post to the writer's accounts elsewhere: the IndieWeb's POSSE, "publish on your own site, syndicate elsewhere".
module Post::Syndicatable
  extend ActiveSupport::Concern

  SYNDICATION_DELAY = 5.minutes
  SYNDICATION_WINDOW = 1.day
  OFFER_WINDOW = 14.days
  BURST_LIMIT = 3

  included do
    has_many :syndications, class_name: "Post::Syndication", dependent: :destroy

    after_commit :syndicate, on: [ :create, :update ], if: :went_live?
  end

  def syndicatable?
    post? && kept? && published? && !scheduled? && !hidden? && blog.syndicates?
  end

  def syndication_offered?
    syndicatable? && published_at.after?(OFFER_WINDOW.ago)
  end

  def syndicate
    return unless syndicatable? && published_at.after?(SYNDICATION_WINDOW.ago)

    unsyndicated_targets.where(automatic: true).each do |target|
      if target.recent_syndications.count >= BURST_LIMIT
        start_syndication(target, error: "More than #{BURST_LIMIT} posts went live within a minute, so this one wasn't shared automatically.")
      else
        start_syndication(target)&.deliver_later
      end
    end
  end

  def syndicate_now
    return unless syndication_offered?

    unsyndicated_targets.each { |target| start_syndication(target) }
    syndications.undelivered.each(&:expedite)
  end

  private
    def unsyndicated_targets
      blog.syndication_targets.where.not(service: syndications.select(:service))
    end

    def start_syndication(target, **attributes)
      syndications.create!(target: target, **attributes)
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
