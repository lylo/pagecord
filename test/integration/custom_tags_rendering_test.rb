require "test_helper"

class CustomTagsRenderingTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:joel)
    login_as @user
    @blog = @user.blog
  end

  test "posts tag only shows visible posts" do
    @blog.posts.create!(title: "Published Post", content: "Content", status: :published, published_at: 2.days.ago)
    @blog.posts.create!(title: "Hidden Post", content: "Content", status: :published, hidden: true, published_at: 1.day.ago)
    @blog.posts.create!(title: "Draft Post", content: "Content", status: :draft, published_at: Time.current)

    page = @blog.pages.create!(title: "Posts Page", content: "{{ posts }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /Published Post/
    assert_select "body", text: /Hidden Post/, count: 0
    assert_select "body", text: /Draft Post/, count: 0
  end

  test "renders posts tag with limit parameter" do
    @blog.posts.visible.each { |p| p.update!(status: :draft) }
    3.times do |i|
      @blog.posts.create!(title: "Post #{i}", content: "Content", status: :published, published_at: (i + 1).minutes.ago)
    end

    page = @blog.pages.create!(title: "Limited Posts", content: "{{ posts | limit: 2 }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".posts-list li", count: 2
    assert_select "body", text: /Post 0/
    assert_select "body", text: /Post 1/
    assert_select "body", text: /Post 2/, count: 0
  end

  test "renders posts tag with card style and limit" do
    @blog.posts.visible.each { |p| p.update!(status: :draft) }
    3.times do |i|
      @blog.posts.create!(title: "Card #{i}", content: "Content", status: :published, published_at: (i + 1).minutes.ago)
    end

    page = @blog.pages.create!(title: "One Card", content: "{{ posts | style: card | limit: 1 }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".post-card", count: 1
    assert_select ".post-card-title", text: "Card 0"
  end

  test "renders posts tag with tag filter" do
    page = @blog.pages.create!(title: "Photography Posts", content: "{{ posts | tag: photography }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /The Art of Street Photography/
    assert_select "body", text: /The Beauty of Landscape Photography/
  end

  test "posts_by_year tag filters link posts" do
    @blog.posts.create!(title: "An Article", content: "Content", status: :published, published_at: 2.days.ago)
    link_post = @blog.posts.create!(title: "A Link Post", content: "Content", link_url: "https://example.com/article", status: :published, published_at: 1.day.ago)

    articles = @blog.pages.create!(title: "Archive", content: "{{ posts_by_year | link_posts: false }}", status: :published)
    get blog_post_url(subdomain: @blog.subdomain, slug: articles.slug)

    assert_select "li", text: /An Article/
    assert_select "li", text: /A Link Post/, count: 0

    links = @blog.pages.create!(title: "Links", content: "{{ posts_by_year | link_posts: true }}", status: :published)
    get blog_post_url(subdomain: @blog.subdomain, slug: links.slug)

    assert_select "li a[href=?]", "/#{link_post.slug}", text: "A Link Post"
    assert_select "li", text: /An Article/, count: 0

    everything = @blog.pages.create!(title: "Everything", content: "{{ posts_by_year | link_posts: yes }}", status: :published)
    get blog_post_url(subdomain: @blog.subdomain, slug: everything.slug)

    assert_select "li", text: /An Article/
    assert_select "li", text: /A Link Post/
  end

  test "renders tags custom tag" do
    page = @blog.pages.create!(title: "Tags", content: "{{ tags }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /photography/
    assert_select "body", text: /technology/
    assert_select "ul.tag-list"
  end

  test "renders table_of_contents tag from page headings" do
    page = @blog.pages.create!(
      title: "Manual",
      content: <<~HTML,
        <h1>Manual</h1>
        {{ table_of_contents }}
        <h2>Getting started</h2>
        <h3>Posting by email</h3>
        <h2>Settings</h2>
      HTML
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "ol.table-of-contents", count: 1
    assert_select "ol.table-of-contents li", count: 3
    assert_select "ol.table-of-contents li.toc-h2 a[href='#getting-started']", "Getting started"
    assert_select "ol.table-of-contents li.toc-h3 a[href='#posting-by-email']", "Posting by email"
    assert_select "ol.table-of-contents li.toc-h2 a[href='#settings']", "Settings"
    assert_select "ol.table-of-contents > li.toc-h2 > ol > li.toc-h3", count: 1
    assert_select "ol.table-of-contents li.toc-h1", count: 0
  end

  test "table_of_contents tag preserves heading order" do
    page = @blog.pages.create!(
      title: "Ordered",
      content: "<p>{{ table_of_contents }}</p><h2>First</h2><h3>Second</h3><h2>Third</h2>",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    doc = Nokogiri::HTML(response.body)
    assert_equal [ "First", "Second", "Third" ], doc.css("ol.table-of-contents a").map(&:text)
  end

  test "table_of_contents tag can render its own heading" do
    page = @blog.pages.create!(
      title: "Manual",
      content: %(<p>{{ table_of_contents | heading: "Table of contents" }}</p><h2>Getting started</h2>),
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "h2.table-of-contents-heading", "Table of contents"
    assert_select "ol.table-of-contents a[href='#table-of-contents']", count: 0
    assert_select "ol.table-of-contents a[href='#getting-started']", "Getting started"
  end

  test "table_of_contents tag renders nothing without matching headings" do
    page = @blog.pages.create!(title: "No TOC", content: "<p>{{ table_of_contents }}</p><h1>Only H1</h1>", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "ol.table-of-contents", count: 0
    assert_not_includes response.body, "{{ table_of_contents }}"
  end

  test "does not process table_of_contents tag inside code" do
    page = @blog.pages.create!(
      title: "TOC Code",
      content: "<p><code>{{ table_of_contents }}</code></p><pre><code>{{ table_of_contents }}</code></pre><h2>Heading</h2>",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "code", text: /{{ table_of_contents }}/, count: 2
    assert_select "ol.table-of-contents", count: 0
  end

  test "renders tags with inline style" do
    page = @blog.pages.create!(title: "Tags Inline", content: "{{ tags | style: inline }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "span.tags-inline"
    assert_select "body", text: /photography/
    assert_select "body", text: /technology/
    # Should not render as a list when inline
    assert_select "ul.tag-list", count: 0
  end

  test "renders inline tags within surrounding text" do
    page = @blog.pages.create!(
      title: "Tags Inline Sentence",
      content: "Before {{ tags | style: inline }} after",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "article.page > .lexxy-content", count: 1
    assert_select "article.page > .lexxy-content", text: /Before/
    assert_select "article.page > .lexxy-content", text: /after/
    assert_select "article.page > .lexxy-content span.tags-inline", count: 1
  end

  test "tag_list only shows tags from visible posts" do
    @blog.posts.create!(title: "Published", content: "Content", status: :published, tag_list: [ "published" ])
    @blog.posts.create!(title: "Draft", content: "Content", status: :draft, tag_list: [ "draft" ])
    @blog.posts.create!(title: "Hidden", content: "Content", status: :published, hidden: true, tag_list: [ "hidden" ])

    page = @blog.pages.create!(title: "Tags", content: "{{ tags }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /published/
    assert_select "body", text: /draft/, count: 0
    assert_select "body", text: /hidden/, count: 0
  end

  test "placeholder-like text in the page cannot corrupt code block protection" do
    page = @blog.pages.create!(
      title: "Sentinel Page",
      content: "<p>___CODE_BLOCK_0___</p><pre><code>{{ posts }}</code></pre>",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /___CODE_BLOCK_0___/
    assert_select "code", text: /\{\{ posts \}\}/
  end

  test "backslash sequences in code blocks survive tag processing" do
    page = @blog.pages.create!(
      title: "Backslash Page",
      content: "<p>{{ tags }}</p><pre><code>puts \"\\\\0 and \\\\' stay literal\"</code></pre>",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "code", text: /\\\\0 and \\\\' stay literal/
  end

  test "handles malformed tags gracefully" do
    page = @blog.pages.create!(title: "Bad Syntax", content: "{{ posts", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /{{ posts/
  end

  test "renders multiple custom tags in same page" do
    page = @blog.pages.create!(
      title: "Multi Tag Page",
      content: "{{ posts | limit: 1 }} and {{ tags }}",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /The Art of Street Photography/
    assert_select "body", text: /photography/
  end

  test "processes custom tags only in pages not posts" do
    @blog.posts.create!(title: "Test Post", content: "Content", status: :published)

    # Create a regular post with custom tag
    regular_post = @blog.posts.create!(
      title: "Regular Post",
      content: "{{ posts }}",
      status: :published,
      is_page: false
    )

    # Create a page with custom tag
    page = @blog.pages.create!(
      title: "Page",
      content: "{{ posts }}",
      status: :published
    )

    # Regular post should show custom tag literally in the content
    get blog_post_url(subdomain: @blog.subdomain, slug: regular_post.slug)
    assert_response :success
    assert_select ".lexxy-content", text: /{{ posts }}/

    # Page should process the custom tag in the content
    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)
    assert_response :success
    assert_select "body", text: /Test Post/
    assert_not_includes response.body, "{{ posts }}"
  end

  test "renders posts tag with year filter" do
    @blog.posts.create!(title: "2024 Post", content: "Content", status: :published, published_at: Date.new(2024, 6, 15))
    @blog.posts.create!(title: "2025 Post", content: "Content", status: :published, published_at: Date.new(2025, 3, 20))

    page = @blog.pages.create!(title: "2025 Posts", content: "{{ posts | year: 2025 }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /2025 Post/
    assert_select "body", text: /2024 Post/, count: 0
  end

  test "year filter and posts_by_year use the author's timezone" do
    @user.update!(timezone: "Helsinki")
    @blog.posts.create!(title: "Newyear", content: "Content", status: :published, published_at: Time.utc(2017, 12, 31, 22, 30))
    @blog.posts.create!(title: "Newyearseve", content: "Content", status: :published, published_at: Time.utc(2017, 12, 31, 21, 30))

    page = @blog.pages.create!(title: "Archive", content: "{{ posts_by_year | year: 2018 }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_select "h2.posts-list-heading", count: 1, text: "2018"
    assert_select "ul.posts-list a", count: 1, text: "Newyear"
  end

  test "renders posts tag with combined limit and tag parameters" do
    page = @blog.pages.create!(title: "Limited Photography", content: "{{ posts | limit: 1 | tag: photography }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # Should show only 1 photography post (the most recent)
    assert_select "body", text: /The Art of Street Photography/
    assert_select "body", text: /The Beauty of Landscape Photography/, count: 0
  end

  test "renders page content before and after a custom tag" do
    page = @blog.pages.create!(
      title: "Mixed Content",
      content: "<p>Intro text</p>{{ posts | limit: 1 }}<p>Outro text</p>",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "article.page > .lexxy-content", count: 1
    assert_select ".lexxy-content", text: /Intro text/
    assert_select ".lexxy-content", text: /Outro text/
    assert_select ".posts-list"
  end

  test "renders posts tag with card style and preserves lazy pagination filters" do
    21.times do |i|
      @blog.posts.create!(
        title: "Card Review #{i + 1}",
        content: "Content",
        status: :published,
        published_at: Time.zone.local(2025, 2, i + 1, 12),
        tag_list: [ "card-review" ]
      )
    end

    page = @blog.pages.create!(
      title: "Card Posts",
      content: "{{ posts | style: card | tag: card-review }}",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".post-card", count: 20

    lazy_frame_src = Nokogiri::HTML(response.body).css("turbo-frame[src]").map { _1["src"] }.find { _1.include?("style=card") }
    assert lazy_frame_src.present?
    assert_includes lazy_frame_src, "page=2"
    assert_includes lazy_frame_src, "tag=card-review"
  end

  test "renders posts tag with stream style and preserves year and sort in lazy pagination" do
    11.times do |i|
      @blog.posts.create!(
        title: "Stream Review #{i + 1}",
        content: "Content",
        status: :published,
        published_at: Time.zone.local(2025, 1, i + 1, 12),
        tag_list: [ "stream-review" ]
      )
    end

    @blog.posts.create!(
      title: "Stream Review 2024",
      content: "Content",
      status: :published,
      published_at: Time.zone.local(2024, 12, 31, 12),
      tag_list: [ "stream-review" ]
    )

    page = @blog.pages.create!(
      title: "Stream Posts",
      content: "{{ posts | style: stream | tag: stream-review | year: 2025 | sort: asc }}",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".post-stream-item", count: 10
    assert_select "body", text: /Stream Review 2024/, count: 0

    lazy_frame_src = Nokogiri::HTML(response.body).css("turbo-frame[src]").map { _1["src"] }.find { _1.include?("style=stream") }
    assert lazy_frame_src.present?
    assert_includes lazy_frame_src, "page=2"
    assert_includes lazy_frame_src, "tag=stream-review"
    assert_includes lazy_frame_src, "year=2025"
    assert_includes lazy_frame_src, "sort=asc"
  end

  test "a page embedding a stream of posts declares a single lightbox controller" do
    get blog_post_url(subdomain: @blog.subdomain, slug: posts(:archive).slug)

    assert_response :success
    assert_select ".post-stream-item", minimum: 1
    assert_select "[data-controller~='lightbox']", count: 1
  end

  test "renders posts tag with gallery style and skips posts without images" do
    @blog.posts.visible.each { |p| p.update!(status: :draft) }

    body_image = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )
    @blog.posts.create!(
      title: "Body Image",
      content: %(<action-text-attachment sgid="#{body_image.attachable_sgid}"></action-text-attachment>),
      status: :published,
      published_at: 1.minute.ago
    )

    post = @blog.posts.create!(title: "Open Graph Image", content: "Content", status: :published, published_at: 2.minutes.ago)
    post.open_graph_image.attach(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")

    @blog.posts.create!(title: "No image post", content: "Content", status: :published, published_at: 10.minutes.ago)

    page = @blog.pages.create!(title: "Gallery", content: "{{ posts | style: gallery }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".posts-gallery .posts-gallery-item", count: 2
    assert_select ".posts-gallery-title", text: "Body Image"
    assert_select ".posts-gallery-title", text: "Open Graph Image"
    assert_select "body", text: /No image post/, count: 0
  end

  test "photos tag shows every photo once, in post order, linked to its post" do
    boats = photo_html("boats")
    older = create_photo_post(photo_html("cliffs"), published_at: 2.days.ago)
    newer = create_photo_post(boats, photo_html("anchor"), boats, published_at: 1.day.ago)

    get_page_with "{{ photos }}"

    assert_equal %w[boats anchor cliffs], photo_alts
    assert_equal [ newer, newer, older ].map { |post| "/#{post.slug}" }, css_select(".photos-gallery a").map { |a| URI(a["href"]).path }
  end

  test "photos tag leaves out icons, sharing images and posts that aren't visible" do
    create_photo_post(photo_html("icon", file: "tiny.jpg"), photo_html("boats"))
    create_photo_post(photo_html("hidden"), hidden: true)
    create_photo_post(photo_html("draft"), status: :draft)
    create_photo_post(photo_html("scheduled"), published_at: 1.day.from_now)
    create_photo_post("Words").open_graph_image.attach(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")

    get_page_with "{{ photos }}"

    assert_equal %w[boats], photo_alts
  end

  test "photos tag filters by the post's tags" do
    create_photo_post(photo_html("boats"), tag_list: [ "photo" ])
    create_photo_post(photo_html("menu"), tag_list: [ "screenshots" ])

    get_page_with "{{ photos | tag: photo }}"
    assert_equal %w[boats], photo_alts

    get_page_with "{{ photos | without_tag: photo }}"
    assert_equal %w[menu], photo_alts
  end

  test "photos tag limit counts photos" do
    create_photo_post(photo_html("boats"), photo_html("anchor"), photo_html("cliffs"))

    get_page_with "{{ photos | limit: 2 }}"

    assert_equal %w[boats anchor], photo_alts
  end

  test "photos tag describes a photo without alt text by its post title" do
    create_photo_post(photo_html(nil), title: "Harbour")

    get_page_with "{{ photos }}"

    assert_equal %w[Harbour], photo_alts
  end

  test "photos tag loads later pages" do
    DynamicVariable::PostsTag.stubs(:page_size_for).returns(1)
    create_photo_post(photo_html("cliffs"), published_at: 2.days.ago, tag_list: [ "photo" ])
    create_photo_post(photo_html("boats"), published_at: 1.day.ago, tag_list: [ "photo" ])

    get_page_with "{{ photos | tag: photo }}"
    assert_equal %w[boats], photo_alts

    get css_select("turbo-frame[src*='style=photos']").first["src"]
    assert_select "turbo-stream[action='append'] img[alt='cliffs']"
    assert_select "img[alt='boats']", count: 0
  end

  test "photos are found in one query however many posts there are" do
    2.times { create_photo_post(photo_html("boats"), photo_html("anchor")) }
    posts = @blog.posts.visible.with_rich_text_content.to_a

    assert_queries_match(/FROM "active_storage_blobs"/, count: 1) { assert_equal 4, Post::Photo.in(posts).size }
  end

  test "renders posts_by_year tag" do
    @blog.posts.create!(title: "2023 Post", content: "Content", status: :published, published_at: Date.new(2023, 6, 15))
    @blog.posts.create!(title: "2024 Post A", content: "Content", status: :published, published_at: Date.new(2024, 3, 20))
    @blog.posts.create!(title: "2024 Post B", content: "Content", status: :published, published_at: Date.new(2024, 8, 10))

    page = @blog.pages.create!(title: "Archive", content: "{{ posts_by_year }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # Should show all posts grouped by year
    assert_select "body", text: /2023/
    assert_select "body", text: /2024/
    assert_select "body", text: /2023 Post/
    assert_select "body", text: /2024 Post A/
    assert_select "body", text: /2024 Post B/
    # See _title_layout: year headings are grouped server-side, so they must
    # not be local_time elements.
    assert_select "article.page h2 time", count: 0
    assert_select "article.page h2.posts-list-heading"
    assert_select "article.page h2.posts-list-heading:not(.has-previous)", count: 1
    assert_select "article.page ul.posts-list[id$='-2024']"
    assert_select "turbo-frame", count: 0
  end

  test "paginates posts_by_year into lazy frames" do
    DynamicVariable::PostsTag.stubs(:page_size_for).returns(2)
    page = @blog.pages.create!(title: "Archive", content: "{{ posts_by_year }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "ul.posts-list li", count: 2
    assert_select "turbo-frame[loading='lazy'][src*='style=by_year'][src*='last_visible_year=2026']"
  end

  test "posts_by_year honours limit" do
    page = @blog.pages.create!(title: "Archive", content: "{{ posts_by_year | limit: 3 }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "ul.posts-list li", count: 3
    assert_select "turbo-frame", count: 0
  end

  test "renders posts_by_year tag with tag filter" do
    page = @blog.pages.create!(title: "Photography Archive", content: "{{ posts_by_year | tag: photography }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /The Art of Street Photography/
    assert_select "body", text: /The Beauty of Landscape Photography/
  end

  test "renders email_subscription tag" do
    @blog.update!(email_subscriptions_enabled: true)
    # Joel user already has an active subscription via fixtures

    page = @blog.pages.create!(title: "Subscribe", content: "{{ email_subscription }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".email-subscriber-form"
  end

  test "handles unknown tag gracefully" do
    page = @blog.pages.create!(title: "Unknown", content: "{{ unknown_tag }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # Unknown tag should appear literally
    assert_includes response.body, "{{ unknown_tag }}"
  end

  test "renders posts tag with multiple tags (OR logic)" do
    page = @blog.pages.create!(title: "Test Page", content: "{{ posts | tag: photography, technology }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # Should show posts with EITHER tag
    assert_select "body", text: /Photography and Technology/
    assert_select "body", text: /The Art of Street Photography/
  end

  test "renders posts_by_year tag with multiple tags (OR logic)" do
    page = @blog.pages.create!(title: "Photography and Tech Archive", content: "{{ posts_by_year | tag: photography, technology }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /Photography and Technology/
    assert_select "body", text: /The Art of Street Photography/
  end

  test "renders posts tag with multiple tags without spaces" do
    page = @blog.pages.create!(title: "Test", content: "{{ posts | tag: photography,technology }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /Photography and Technology/
    assert_select "body", text: /The Art of Street Photography/
  end

  test "posts tag renders datetime not just date" do
    page = @blog.pages.create!(title: "Archive", content: "{{ posts }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # Should render full datetime with time component (19:45), not midnight
    assert_select "time[datetime$='T19:45:00Z']"
  end

  test "posts_by_year tag renders datetime not just date" do
    page = @blog.pages.create!(title: "Archive", content: "{{ posts_by_year }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # Should render full datetime with time component (19:45), not midnight
    assert_select "time[datetime$='T19:45:00Z']"
  end

  test "does not process custom tags inside code blocks" do
    page = @blog.pages.create!(
      title: "Code Example",
      content: "<p>Here is how to use the posts tag:</p><pre><code>{{ posts }}</code></pre><p>And here is the actual tag:</p>{{ posts }}",
      status: :published
    )

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # The code block should contain literal {{ posts }}
    assert_select "pre code", text: /{{ posts }}/
    # But the actual tag outside code should be processed (rendered as list)
    assert_select ".posts-list"
  end

  test "renders posts tag with sort asc" do
    @blog.posts.create!(title: "Oldest Post", content: "Content", status: :published, published_at: 3.days.ago)
    @blog.posts.create!(title: "Newest Post", content: "Content", status: :published, published_at: 1.day.ago)

    page = @blog.pages.create!(title: "Sorted Posts", content: "{{ posts | sort: asc }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # Oldest post should appear before newest post
    oldest_pos = response.body.index("Oldest Post")
    newest_pos = response.body.index("Newest Post")
    assert oldest_pos < newest_pos, "Expected oldest post to appear before newest post with sort: asc"
  end

  test "renders posts_by_year tag with sort asc" do
    @blog.posts.create!(title: "2022 Post", content: "Content", status: :published, published_at: Date.new(2022, 6, 15))
    @blog.posts.create!(title: "2024 Post", content: "Content", status: :published, published_at: Date.new(2024, 3, 20))

    page = @blog.pages.create!(title: "Archive Asc", content: "{{ posts_by_year | sort: asc }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    # 2022 year group should appear before 2024 year group
    year_2022_pos = response.body.index("2022")
    year_2024_pos = response.body.index("2024")
    assert year_2022_pos < year_2024_pos, "Expected 2022 to appear before 2024 with sort: asc"
  end

  test "renders posts tag with sort asc and tag filter" do
    @blog.posts.create!(title: "Old Photo", content: "Content", status: :published, published_at: 10.days.ago, tag_list: [ "photography" ])
    @blog.posts.create!(title: "New Photo", content: "Content", status: :published, published_at: 1.day.ago, tag_list: [ "photography" ])

    page = @blog.pages.create!(title: "Sorted Photography", content: "{{ posts | sort: asc | tag: photography }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    old_pos = response.body.index("Old Photo")
    new_pos = response.body.index("New Photo")
    assert old_pos < new_pos, "Expected oldest photo post to appear before newest with sort: asc"
  end

  test "renders updated_at tag" do
    page = @blog.pages.create!(title: "Updated", content: "Last updated: {{ updated_at }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "article.page > .lexxy-content", count: 1
    assert_select "article.page > .lexxy-content", text: /Last updated:/
    assert_select "article.page > .lexxy-content time.updated-at", count: 1
    assert_select "time.updated-at"
  end

  test "renders updated_at tag with named formats" do
    %w[datetime long long_datetime dd_mm_yyyy mm_dd_yyyy yyyy_mm_dd dd.mm.yyyy yyyy-mm-dd].each do |fmt|
      page = @blog.pages.create!(title: "Updated #{fmt}", content: "{{ updated_at format: #{fmt} }}", status: :published)

      get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

      assert_response :success
      assert_select "time.updated-at", minimum: 1
    end
  end

  test "updated_at tag defaults to the blog's date format" do
    @blog.update!(date_format: "dd-mm-yyyy")
    page = @blog.pages.create!(title: "Updated", content: "{{ updated_at }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_select "time.updated-at[data-format=?]", "%d-%m-%Y"
  end

  test "updated_at tag with content scope shows the latest visible post or page" do
    page = @blog.pages.create!(title: "Home", content: "{{ updated_at | scope: content }}", status: :published)
    travel 1.hour
    @blog.posts.create!(title: "Post", content: "Content", status: :published)
    travel 1.hour
    latest = @blog.pages.create!(title: "Now", content: "Content", status: :published)
    travel 1.hour
    @blog.posts.create!(title: "Draft", content: "Content", status: :draft)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_select "time.updated-at[datetime=?]", latest.updated_at.utc.iso8601
  end

  test "updated_at tag with posts scope ignores pages" do
    post = @blog.posts.create!(title: "Post", content: "Content", status: :published, published_at: 1.day.ago)
    travel 1.hour
    page = @blog.pages.create!(title: "Home", content: "{{ updated_at | scope: posts }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_select "time.updated-at[datetime=?]", post.updated_at.utc.iso8601
  end

  test "updated_at tag with pages scope ignores posts" do
    page = @blog.pages.create!(title: "Home", content: "{{ updated_at | scope: pages }}", status: :published)
    travel 1.hour
    @blog.posts.create!(title: "Post", content: "Content", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_select "time.updated-at[datetime=?]", page.updated_at.utc.iso8601
  end

  test "renders contact_form tag for premium user" do
    assert @user.has_premium_access?

    page = @blog.pages.create!(title: "Contact", content: "{{ contact_form }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".contact-form"
    assert_select "form[action='#{contact_messages_path}']"
  end

  test "contact_form tag renders nothing for non-premium user" do
    @user.subscription.destroy
    @user.update!(created_at: 30.days.ago)

    assert_not @user.reload.has_premium_access?

    page = @blog.pages.create!(title: "Contact", content: "{{ contact_form }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".contact-form", count: 0
    # Should not show the literal tag either
    assert_not_includes response.body, "{{ contact_form }}"
  end

  # Language filter tests
  test "renders posts tag with lang filter - explicit locale match" do
    @blog.update!(locale: "en")
    @blog.posts.create!(title: "English Post", content: "Content", status: :published, locale: "en")
    @blog.posts.create!(title: "Spanish Post", content: "Content", status: :published, locale: "es")

    page = @blog.pages.create!(title: "English Posts", content: "{{ posts | lang: en }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /English Post/
    assert_select "body", text: /Spanish Post/, count: 0
  end

  test "renders posts tag with lang filter - includes inherited posts when matching blog locale" do
    @blog.update!(locale: "en")
    @blog.posts.create!(title: "Explicit English", content: "Content", status: :published, locale: "en")
    @blog.posts.create!(title: "Inherited English", content: "Content", status: :published, locale: nil)
    @blog.posts.create!(title: "Spanish Post", content: "Content", status: :published, locale: "es")

    page = @blog.pages.create!(title: "English Posts", content: "{{ posts | lang: en }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /Explicit English/
    assert_select "body", text: /Inherited English/
    assert_select "body", text: /Spanish Post/, count: 0
  end

  test "renders posts tag with lang filter - excludes inherited posts when not matching blog locale" do
    @blog.update!(locale: "en")
    @blog.posts.create!(title: "Explicit Spanish", content: "Content", status: :published, locale: "es")
    @blog.posts.create!(title: "Inherited English", content: "Content", status: :published, locale: nil)

    page = @blog.pages.create!(title: "Spanish Posts", content: "{{ posts | lang: es }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /Explicit Spanish/
    assert_select "body", text: /Inherited English/, count: 0
  end

  test "renders posts_by_year tag with lang filter" do
    @blog.update!(locale: "en")
    @blog.posts.create!(title: "2024 English Post", content: "Content", status: :published, locale: "en", published_at: Date.new(2024, 6, 15))
    @blog.posts.create!(title: "2024 Spanish Post", content: "Content", status: :published, locale: "es", published_at: Date.new(2024, 6, 15))

    page = @blog.pages.create!(title: "English Archive", content: "{{ posts_by_year | lang: en }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /2024 English Post/
    assert_select "body", text: /2024 Spanish Post/, count: 0
  end

  test "lang filter normalizes regional variants" do
    @blog.update!(locale: "pt")
    @blog.posts.create!(title: "Portuguese Post", content: "Content", status: :published, locale: "pt")

    page = @blog.pages.create!(title: "Portuguese Posts", content: "{{ posts | lang: pt-BR }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "body", text: /Portuguese Post/
  end

  test "renders search tag" do
    page = @blog.pages.create!(title: "Archive", content: "{{ search }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select ".search-form"
    assert_select "form[action='#{blog_search_path}']"
    assert_select "input[name='q']"
  end

  test "search tag renders the field unfocused and empty" do
    page = @blog.pages.create!(title: "Archive", content: "{{ search }}", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_response :success
    assert_select "input[name='q'][autofocus]", count: 0
    assert_select "input[name='q'][value]", count: 0
  end

  private

    def get_page_with(content)
      page = @blog.pages.create!(title: "Page", content: content, status: :published)
      get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)
      assert_response :success
    end

    def create_photo_post(*content, **attributes)
      @blog.posts.create!(title: "Photos", content: content.join, status: :published, **attributes)
    end

    def photo_html(alt, file: "space.jpg")
      blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture(file).open, filename: file, content_type: "image/jpeg")
      blob.analyze
      %(<action-text-attachment sgid="#{blob.attachable_sgid}" alt="#{alt}"></action-text-attachment>)
    end

    def photo_alts
      css_select(".photos-gallery img").map { |img| img["alt"] }
    end
end
