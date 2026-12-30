class User < ApplicationRecord
  include Discard::Model
  include Onboardable, Subscribable, PasswordSecured, PasskeySecured, Screenable, NewsletterSending

  has_many :all_blogs, -> { with_discarded }, class_name: "Blog", dependent: :destroy, inverse_of: :user
  has_many :blogs, -> { kept.order(:created_at) }, inverse_of: :user
  has_many :post_digests, through: :all_blogs
  has_many :access_requests, dependent: :destroy
  has_many :email_change_requests, dependent: :destroy
  has_many :marketing_emails, dependent: :destroy
  has_many :cancellations

  accepts_nested_attributes_for :blogs

  generates_token_for :marketing_email_unsubscribe

  scope :purgeable_discarded, ->(before:) {
    discarded
      .left_outer_joins(:subscription)
      .where("users.discarded_at < ?", before)
      .where(
        "subscriptions.id IS NULL OR subscriptions.plan = ? OR subscriptions.next_billed_at <= ?",
        Subscription.plans[:complimentary],
        Time.current
      )
  }

  scope :purgeable_unverified, ->(before:) {
    where(verified: false).where(created_at: ...before).where.missing(:subscription)
  }

  scope :with_blank_blog, -> {
    kept.where(verified: true, admin: false).where.missing(:subscription)
      .where(id: Blog.kept.select(:user_id))
      .where.not(id: Post.joins(:blog).select("blogs.user_id"))
      .where.not(id: Note.joins(:blog).select("blogs.user_id"))
      .where.not(id: Blog.reviewable.select(:user_id))
  }

  after_update_commit -> { blogs.each(&:touch) }, if: :saved_change_to_timezone?

  after_undiscard do
    AccountTombstone.where(user_id: id).delete_all
    cancellations.account.delete_all
  end

  validates :password, length: { minimum: 12 }, confirmation: true, allow_blank: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  normalizes :email, with: -> { it.downcase.strip }

  def verify!
    self.update! verified: true
  end

  def blog
    blogs.first
  end

  def blog_limit
    return Blog::MAX_BLOGS_ADMIN if admin?

    subscribed? ? Blog::MAX_BLOGS_PAID : Blog::MAX_BLOGS_FREE
  end

  # Fresh each call: a quota read after a save that attached images must not
  # return the count from before it.
  def upload_quota
    UploadQuota.new(self)
  end

  def pending_email_change_request
    email_change_requests.active.pending.order(created_at: :desc).first
  end
end
