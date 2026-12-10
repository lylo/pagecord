class CustomNavigationItem < NavigationItem
  validates :url, presence: true
  validate { errors.add(:url, "needs to be an http, https, mailto or relative URL") if url.present? && link_url.nil? }

  def link_url
    url if Loofah::HTML5::Scrub.allowed_uri?(url)
  end
end
