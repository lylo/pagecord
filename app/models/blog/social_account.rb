class Blog::SocialAccount < ApplicationRecord
  belongs_to :blog
  has_many :shares, class_name: "Post::Share", dependent: :destroy

  enum :platform, { bluesky: "bluesky" }

  encrypts :secret

  normalizes :handle, with: -> { it.strip.delete_prefix("@").downcase }
  normalizes :secret, with: -> { it.strip }

  validates :handle, :secret, presence: true
  validates :platform, uniqueness: { scope: :blog_id }
  validate :credentials_accepted, if: -> { errors.empty? && (handle_changed? || secret_changed?) }

  def client
    Bluesky.new(handle: handle, app_password: secret)
  end

  private
    def credentials_accepted
      client.verify
    rescue Bluesky::Error => e
      errors.add(:base, e.message)
    end
end
