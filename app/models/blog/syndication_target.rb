class Blog::SyndicationTarget < ApplicationRecord
  class Error < StandardError; end
  class Unauthorized < Error; end

  SERVICES = %w[ bluesky ]

  self.inheritance_column = :service

  belongs_to :blog
  has_many :syndications, class_name: "Post::Syndication", foreign_key: :target_id, inverse_of: :target, dependent: :nullify

  before_destroy(prepend: true) { syndications.undelivered.delete_all }
  after_update_commit -> { syndications.pending.each(&:cancel) }, if: -> { saved_change_to_automatic?(to: false) }

  encrypts :secret

  validates :service, uniqueness: { scope: :blog_id }

  def self.sti_name
    name.demodulize.underscore
  end

  def self.sti_class_for(service)
    raise ActiveRecord::SubclassNotFound, "There is no syndication service called #{service}" unless service.to_s.in?(SERVICES)

    Blog::SyndicationTarget.const_get(service.to_s.camelize, false)
  end

  def service_name
    service.titleize
  end

  def recent_syndications
    syndications.where(created_at: 1.minute.ago.., error: nil, cancelled_at: nil)
  end

  def unauthorized?
    unauthorized_at?
  end
end
