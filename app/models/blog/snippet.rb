class Blog::Snippet < ApplicationRecord
  self.table_name = "blog_snippets"

  NAME_FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/
  MAX_HTML_SIZE = 64.kilobytes
  MAX_PER_BLOG = 25

  belongs_to :blog, touch: true

  normalizes :name, with: -> { it.strip.downcase }
  normalizes :html, with: -> { it.gsub(/\r\n?/, "\n").strip }

  validates :name, presence: true, length: { maximum: 50 }, uniqueness: { scope: :blog_id }
  validates :name, format: { with: NAME_FORMAT, message: "can only contain letters, numbers and hyphens" }, allow_blank: true
  validates :html, presence: true
  validate :html_within_size_limit
  validate :blog_has_room, on: :create
  validate :name_not_in_use, on: :update, if: :name_changed?

  before_destroy :ensure_not_in_use

  def pages
    blog.pages.kept.by_snippet_name[name_in_database]
  end

  def tag
    "{{ snippet | name: #{name_in_database} }}"
  end

  private

    def blog_has_room
      errors.add(:base, "You can have up to #{MAX_PER_BLOG} snippets") if blog && blog.snippets.count >= MAX_PER_BLOG
    end

    def name_not_in_use
      if (titles = page_titles)
        errors.add(:name, "can't be changed while it's used on #{titles}")
      end
    end

    def ensure_not_in_use
      if (titles = page_titles)
        errors.add(:base, "This snippet is used on #{titles}. Remove it from there first.")
        throw :abort
      end
    end

    def page_titles
      pages.map(&:display_title).to_sentence.presence
    end

    def html_within_size_limit
      if html.to_s.bytesize > MAX_HTML_SIZE
        errors.add(:html, "is too large (maximum is #{MAX_HTML_SIZE / 1.kilobyte}KB)")
      end
    end
end
