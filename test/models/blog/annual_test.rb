require "test_helper"

class Blog::AnnualTest < ActiveSupport::TestCase
  setup do
    @blog = blogs(:joel)
    @year = Date.current.year - 1
    @posts = @blog.posts.visible.order(:id).to_a
  end

  test "a blog with enough posts across enough months gets an annual" do
    spread_posts_over_months 3

    assert_includes Blog::Annual.candidates(@year), @blog
    assert Blog::Annual.compile(@blog, @year).persisted?
  end

  test "a blog that wrote everything in one month gets no annual" do
    spread_posts_over_months 1

    assert_not Blog::Annual.compile(@blog, @year).persisted?
  end

  test "an annual that no longer qualifies is removed when recompiled" do
    spread_posts_over_months 3
    Blog::Annual.compile(@blog, @year)
    spread_posts_over_months 1

    assert_difference -> { @blog.annuals.count }, -1 do
      Blog::Annual.compile(@blog, @year)
    end
  end

  test "compiling records the year's writing" do
    spread_posts_over_months 3
    upvotes(:one).update_columns(created_at: Time.zone.local(@year, 6, 1))

    annual = Blog::Annual.compile(@blog, @year)

    assert_equal @posts.size, annual.posts
    assert_operator annual.words, :>, 0
    assert_equal @posts.size, annual.months.sum
    assert_equal 1, annual.likes
  end

  test "compiling keeps no read, comment or subscriber counts" do
    spread_posts_over_months 3

    stats = Blog::Annual.compile(@blog, @year).stats

    assert_empty stats.keys & %w[ reads comments subscribers ]
    assert stats["top_post_ids"].all?(Integer)
  end

  test "unknown traffic isn't a country, and naming stops at a country that can't be named" do
    spread_posts_over_months 3
    Analytics::Countries.any_instance.stubs(:country_data).returns([ { code: "XX" }, { code: "GB" }, { code: "ZZ" }, { code: "NL" } ])

    annual = Blog::Annual.compile(@blog, @year)

    assert_equal 3, annual.countries
    assert_equal [ "the United Kingdom" ], annual.top_country_names
  end

  test "a blog without a subscription keeps no picture count" do
    spread_posts_over_months 3
    User.any_instance.stubs(:subscribed?).returns(false)

    annual = Blog::Annual.compile(@blog, @year)

    assert_nil annual.pictures
    assert_not annual.includes_pictures?
  end

  test "most-read posts hidden since compiling are left out" do
    annual = Blog::Annual.new(blog: @blog, stats: { "top_post_ids" => @posts.first(2).map(&:id) })
    @posts.first.update_columns(hidden: true)

    assert_equal [ @posts.second ], annual.most_read_posts
  end

  test "recompiling keeps one annual a year" do
    spread_posts_over_months 3
    Blog::Annual.compile(@blog, @year)

    assert_no_difference -> { @blog.annuals.count } do
      Blog::Annual.compile(@blog, @year)
    end
  end

  test "a year's annual is announced until Twelfth Night" do
    annual = @blog.annuals.create!(year: 2026)

    travel_to(Date.new(2026, 12, 7)) { assert_equal annual, @blog.annual_to_announce }
    travel_to(Date.new(2027, 1, 5)) { assert_equal annual, @blog.annual_to_announce }
    travel_to(Date.new(2027, 1, 6)) { assert_nil @blog.annual_to_announce }
  end

  test "an annual is named after the blog's address" do
    assert_equal "@joel", Blog::Annual.new(blog: @blog).name

    @blog.custom_domain = "www.example.com"
    assert_equal "www.example.com", Blog::Annual.new(blog: @blog).name
  end

  test "the word count is compared with the longest book it beats" do
    annual = Blog::Annual.new(stats: { "words" => 31_240 })

    assert_equal "Animal Farm", annual.longer_than
    assert_nil Blog::Annual.new(stats: { "words" => 400 }).longer_than
  end

  private
    def spread_posts_over_months(months)
      @posts.each_with_index do |post, index|
        post.update_columns(published_at: Time.zone.local(@year, 1 + (index % months) * 4, 10, 9))
      end
    end
end
