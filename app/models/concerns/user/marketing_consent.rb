# users.marketing_consent is the record of consent to the newsletter and tips emails.
# The newsletter is sent from blog.pagecord.com, so a consenting user is kept as one of its subscribers.
module User::MarketingConsent
  extend ActiveSupport::Concern

  included do
    has_one :newsletter_subscriber, class_name: "EmailSubscriber", dependent: :nullify

    generates_token_for :unsubscribe

    after_save_commit :sync_newsletter_subscriber, if: -> { saved_change_to_marketing_consent? || saved_change_to_verified? || saved_change_to_email? }
  end

  private

    def sync_newsletter_subscriber
      return unless newsletter = Blog.find_by(subdomain: "blog")

      subscribers = newsletter.email_subscribers
      mine = subscribers.where(user_id: id).or(subscribers.where(email: email))

      if verified? && marketing_consent?
        subscriber = mine.order(:user_id).first || subscribers.new
        mine.where.not(id: subscriber.id).destroy_all
        subscriber.update!(user: self, email: email, confirmed_at: subscriber.confirmed_at || Time.current)
      else
        mine.destroy_all
      end
    end
end
