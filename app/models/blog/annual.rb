class Blog::Annual < ApplicationRecord
  MINIMUM_POSTS = 5
  MINIMUM_MONTHS = 3
  WORDS_PER_MINUTE = 230
  PHOTOS = 5
  PHOTO_TYPES = %w[ image/jpeg image/png image/webp ].freeze
  COUNTRIES_WITH_ARTICLE = %w[ US GB NL CZ AE PH ].freeze

  BOOKS = {
    950 => "The Tale of Peter Rabbit",
    16_000 => "The Little Prince",
    21_800 => "The Metamorphosis",
    29_900 => "Animal Farm",
    38_000 => "Heart of Darkness",
    47_100 => "The Great Gatsby",
    74_800 => "Frankenstein",
    95_000 => "The Hobbit",
    122_000 => "Pride and Prejudice",
    183_800 => "Jane Eyre",
    206_000 => "Moby-Dick",
    587_000 => "War and Peace"
  }.freeze

  belongs_to :blog

  store_accessor :stats, :posts, :words, :months, :weekday, :part_of_day, :countries, :top_countries, :top_post_ids, :likes,
    :pictures, :photo_ids

  # The year is padded to cover every timezone, so qualifies? has the final say.
  def self.candidates(year)
    year_in_any_timezone = (Time.utc(year) - 14.hours)..(Time.utc(year).end_of_year + 12.hours)
    busy = Post.visible.posts.where(published_at: year_in_any_timezone).group(:blog_id).having("count(*) >= ?", MINIMUM_POSTS)

    Blog.kept.with_kept_user.where(id: busy.select(:blog_id))
  end

  def self.compile(blog, year)
    find_or_initialize_by(blog: blog, year: year).tap { it.qualifies? ? it.compile : it.destroy }
  end

  def qualifies?
    published_posts.size >= MINIMUM_POSTS && published_times.map(&:month).uniq.size >= MINIMUM_MONTHS
  end

  def compile
    update!(stats: writing_stats.merge(reader_stats, picture_stats))
  end

  def name
    blog.custom_domain.presence || "@#{blog.subdomain}"
  end

  def reading_minutes
    (words / WORDS_PER_MINUTE.to_f).ceil
  end

  def longer_than
    BOOKS.select { |length, _| words > length }.values.last
  end

  def busiest_month
    Date::MONTHNAMES[months.index(months.max) + 1]
  end

  def writing_habit
    "#{Date::DAYNAMES[weekday]} #{part_of_day.pluralize}"
  end

  def photos
    ActiveStorage::Blob.where(id: photo_ids).index_by(&:id).values_at(*photo_ids).compact
  end

  def top_country_names
    Array(top_countries).map { |code| "#{"the " if code.in?(COUNTRIES_WITH_ARTICLE)}#{Country.new(code).name}" }
  end

  def includes_pictures?
    !pictures.nil?
  end

  def most_read_posts
    blog.posts.visible.where(id: top_post_ids).index_by(&:id).values_at(*top_post_ids).compact
  end

  def headline_stats
    { "posts" => posts, "words" => words, "countries reading" => countries, "pictures" => pictures, "likes" => likes }
      .select { |_, count| count.to_i.positive? }.first(4)
  end

  private

    def timezone
      blog.user.timezone
    end

    def year_range
      Time.find_zone(timezone).local(year).all_year
    end

    def published_posts
      @published_posts ||= blog.posts.visible.where(published_at: year_range).with_rich_text_content.to_a
    end

    def published_times
      published_posts.map { it.published_at.in_time_zone(timezone) }
    end

    def writing_stats
      {
        "posts" => published_posts.size,
        "words" => published_posts.sum { it.plain_text_content.split.size },
        "months" => (1..12).map { |month| published_times.count { it.month == month } },
        "weekday" => most_common(published_times.map(&:wday)),
        "part_of_day" => most_common(published_times.map { part_of_day_at(it.hour) })
      }
    end

    def reader_stats
      date = Date.new(year)
      countries = Analytics::Countries.new(blog, timezone).country_data("year", date, limit: 300).pluck(:code)
        .reject { Country.new(it).unknown? }

      {
        "countries" => countries.size,
        "top_countries" => countries.first(3).take_while { Country::COUNTRIES.key?(it) },
        "top_post_ids" => most_read(date),
        "likes" => Upvote.joins(:post).where(posts: { blog_id: blog.id }, created_at: year_range).count
      }
    end

    def most_read(date)
      ids = Analytics::Leaderboard.new(blog, timezone).post_popularity_data("year", date).filter_map { it[:post_id] }
      visible = blog.posts.visible.where(id: ids).ids

      ids.select { it.in?(visible) }.first(5)
    end

    def picture_stats
      images = ActiveStorage::Attachment.where(record_type: "ActionText::RichText", name: "embeds", record_id: published_posts.map { it.rich_text_content.id })
        .joins(:blob).where("active_storage_blobs.content_type LIKE 'image/%'")
        .order(:id).pluck(:record_id, :blob_id, "active_storage_blobs.content_type")

      first_photos = images.select { PHOTO_TYPES.include?(it.last) }.group_by(&:first).transform_values { it.first[1] }
      liked_first = published_posts.sort_by { [ -it.upvotes_count, -it.published_at.to_i ] }

      { "pictures" => (images.size if blog.user.subscribed?), "photo_ids" => liked_first.filter_map { first_photos[it.rich_text_content.id] }.first(PHOTOS) }.compact
    end

    def part_of_day_at(hour)
      case hour
      when 5...12 then "morning"
      when 12...17 then "afternoon"
      when 17...22 then "evening"
      else "night"
      end
    end

    def most_common(values)
      values.tally.max_by(&:last)&.first
    end
end
