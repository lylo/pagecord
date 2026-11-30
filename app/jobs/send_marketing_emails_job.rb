class SendMarketingEmailsJob < ApplicationJob
  queue_as :default

  SEND_HOUR = 9

  def perform
    writing_nudge_candidates.find_each do |user|
      with_sentry_context(user: user, blog: user.blog) do
        next unless due_writing_nudge?(user)

        user.marketing_emails.writing_nudge.create!
        MarketingMailer.with(user: user).writing_nudge.deliver_later
      end
    end
  end

  private

    def writing_nudge_candidates
      users = User.kept
                  .where(verified: true, marketing_consent: true, created_at: 30.days.ago..)
                  .where.missing(:subscription)
                  .where(id: Blog.kept.select(:user_id))
                  .where.not(id: User::MarketingEmail.writing_nudge.select(:user_id))
      recent_posts = Post.posts.kept.published.where(created_at: window)

      users.where(created_at: window).or(users.where(id: Blog.kept.where(id: recent_posts.select(:blog_id)).select(:user_id)))
    end

    def due_writing_nudge?(user)
      return false unless Time.current.in_time_zone(user.timezone).hour == SEND_HOUR

      posts = user.blog.posts.kept.published
      posts.none? || (posts.one? && window.cover?(posts.first.created_at))
    end

    def window
      7.days.ago..3.days.ago
    end
end
