class PageNavigationItem < NavigationItem
  belongs_to :post

  validates :post, presence: true
  validate :post_on_this_blog

  def label
    post&.display_title
  end

  def link_url
    Rails.application.routes.url_helpers.blog_post_path(post.slug)
  end

  private

    def post_on_this_blog
      errors.add(:post, :invalid) if post && post.blog_id != blog_id
    end
end
