class Passkey < ApplicationRecord
  belongs_to :user

  validates :external_id, uniqueness: true

  def self.domain
    Rails.application.config.x.domain
  end

  # The one address a passkey's reply may come from: the app's own, never a blog on a subdomain.
  def self.origin
    Rails.application.routes.url_helpers.root_url(**Rails.application.config.action_controller.default_url_options).chomp("/")
  end
end
