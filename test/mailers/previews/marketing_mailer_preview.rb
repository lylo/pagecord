class MarketingMailerPreview < ActionMailer::Preview
  def writing_nudge_no_posts
    writing_nudge(posts: 0, pages: false)
  end

  def writing_nudge_no_posts_with_a_page
    writing_nudge(posts: 0, pages: true)
  end

  def writing_nudge_one_post
    writing_nudge(posts: 1, pages: false)
  end

  def writing_nudge_one_post_with_a_page
    writing_nudge(posts: 1, pages: true)
  end

  private

    # Renders inside a rolled-back transaction, so any dev user can be put in each state
    def writing_nudge(posts:, pages:)
      email = nil

      ActiveRecord::Base.transaction do
        user = User.joins(:blogs).first
        user.blog.all_posts.update_all(discarded_at: Time.current)
        user.blog.posts.create!(title: "Hello", content: "Hello") if posts == 1
        user.blog.pages.create!(title: "About", content: "About me") if pages

        email = MarketingMailer.with(user: user).writing_nudge.tap(&:message)
        raise ActiveRecord::Rollback
      end

      email
    end
end
