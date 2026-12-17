class Blog::SocialAccount < ApplicationRecord
  APP_PASSWORD = /\A[a-z0-9]{4}(-[a-z0-9]{4}){3}\z/

  belongs_to :blog
  has_many :shares, class_name: "Post::Share", dependent: :nullify

  before_destroy(prepend: true) { shares.undelivered.delete_all }

  enum :platform, { bluesky: "bluesky" }, validate: true

  encrypts :secret

  normalizes :handle, with: -> { it.strip.delete_prefix("@").downcase }
  normalizes :secret, with: -> { it.strip.downcase }

  validates :handle, presence: true
  validates :platform, uniqueness: { scope: :blog_id }
  validate :secret_is_an_app_password
  validate :accepted_by_platform, if: -> { errors.empty? && (handle_changed? || secret_changed?) }

  after_update_commit -> { shares.pending.each(&:cancel) }, if: -> { saved_change_to_automatic?(to: false) }

  def recent_shares
    shares.where(created_at: 1.minute.ago.., error: nil, cancelled_at: nil)
  end

  def unauthorized?
    unauthorized_at?
  end

  def client
    Bluesky.new(identifier: uid || handle, app_password: secret)
  end

  private
    def secret_is_an_app_password
      errors.add(:base, "That isn't an app password. Bluesky app passwords look like xxxx-xxxx-xxxx-xxxx.") unless APP_PASSWORD.match?(secret.to_s)
    end

    def accepted_by_platform
      account = client
      self.uid, self.handle = account.did, account.handle
    rescue Bluesky::Unauthorized, Bluesky::Refused
      errors.add(:base, "Bluesky didn't accept that handle and app password. Accounts hosted outside Bluesky's own servers aren't supported yet.")
    rescue Bluesky::Error => e
      errors.add(:base, e.message)
    end
end
