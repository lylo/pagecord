class RemoveBlankBlogsJob < ApplicationJob
  queue_as :default

  MINIMUM_AGE = 180.days
  REMOVE_AFTER = 30.days
  WARNINGS_PER_RUN = 50

  def perform
    clear_warnings_no_longer_due
    removed = remove_warned
    warned = warn_due

    Rails.logger.info "[RemoveBlankBlogs] warned=#{warned} removed=#{removed}"
  end

  private

    def clear_warnings_no_longer_due
      User.kept.where.not(blank_blog_warned_at: nil)
          .where.not(id: User.with_blank_blog.select(:id))
          .update_all(blank_blog_warned_at: nil)
    end

    def remove_warned
      users = User.with_blank_blog.where(blank_blog_warned_at: ...REMOVE_AFTER.ago.beginning_of_day)

      users.count { |user| attempt { remove(user) } }
    end

    def remove(user)
      user.transaction do
        user.update_columns(blank_blog_warned_at: nil)
        user.discard!
        AccountTombstone.record!(user, reason: :inactive)
      end
      user.blogs.each(&:touch)
    end

    def warn_due
      users = User.with_blank_blog
                  .where(created_at: ...MINIMUM_AGE.ago, blank_blog_warned_at: nil)
                  .order(:created_at)
                  .limit(WARNINGS_PER_RUN)

      users.count do |user|
        attempt do
          last_day = REMOVE_AFTER.from_now.in_time_zone(user.timezone).to_date
          BlankBlogMailer.with(user: user, last_day: last_day).removal_warning.deliver_now
          user.update_columns(blank_blog_warned_at: Time.current)
        end
      end
    end

    def attempt
      yield
      true
    rescue => error
      Sentry.capture_exception(error)
      false
    end
end
