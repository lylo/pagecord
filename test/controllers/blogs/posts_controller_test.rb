require "test_helper"

class Blogs::PostsControllerTest < ActionDispatch::IntegrationTest
  include RoutingHelper

  setup do
    @blog = blogs(:joel)

    host_subdomain! @blog.subdomain

    Rails.cache.clear
  end

  test "should get index as stream of posts" do
    get blog_posts_path

    assert_response :success
    assert_not_nil assigns(:posts)
    assert_select ".stream_layout", count: 1
  end

  test "only attaches the audio player to posts with audio" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("audio"), filename: "track.mp3", content_type: "audio/mpeg")
    with_audio = @blog.posts.create!(title: "Track", content: ActionText::Attachment.from_attachable(blob).to_html)

    get blog_post_path(with_audio.slug)
    assert_select ".post-body[data-controller~=audio-player][data-audio-player-play-label-value=Play][data-audio-player-title-value=Track]"

    get blog_post_path(posts(:one).slug)
    assert_select ".post-body[data-controller=syntax-highlight]"
  end

  test "should render the avatar for a blog on the free plan" do
    free_blog = blogs(:vivian)
    assert free_blog.user.on_free_plan?

    free_blog.avatar.attach(io: file_fixture("avatar.png").open, filename: "avatar.png", content_type: "image/png")
    host_subdomain! free_blog.subdomain

    get blog_posts_path

    assert_response :success
    assert_select ".avatar-container .avatar img", count: 1
  end

  test "should render a list of post titles" do
    @blog.title_layout!

    get blog_posts_path

    assert_response :success
    assert_select ".title_layout", count: 1
    assert_select ".year-header", minimum: 1
    # Year headings are grouped server-side, so they must not be local_time
    # elements — the reader's timezone would relabel a group it didn't regroup.
    assert_select ".year-header time", count: 0
  end

  test "a list of post titles groups years in the author's timezone" do
    @blog.user.update!(timezone: "Helsinki")
    @blog.posts.update_all(published_at: Time.utc(2024, 12, 31, 22, 30))
    @blog.title_layout!

    get blog_posts_path

    assert_select ".year-header", count: 1, text: "2025"
  end

  test "renders in UTC when the author's timezone is blank" do
    @blog.user.update_column(:timezone, "")

    get blog_posts_path

    assert_response :success
  end

  test "a list of post titles does not load post content" do
    @blog.title_layout!

    assert_no_queries_match(/FROM "action_text_rich_texts" WHERE .*"record_id" IN/) { get blog_posts_path }
    assert_response :success
  end

  test "the RSS feed of a title layout blog renders post content" do
    @blog.title_layout!

    get blog_posts_path(format: :rss)

    assert_response :success
    assert_includes response.body, "<description>"
  end

  test "should render dates in the blog's date format" do
    @blog.update!(date_format: "yyyy-mm-dd")

    get blog_posts_path
    assert_select "time.dt-published[data-format=?]", "%Y-%m-%d", minimum: 1

    @blog.title_layout!

    get blog_posts_path
    assert_select ".post-row time[data-format=?]", "%m-%d", minimum: 1
  end

  test "should render cards" do
    @blog.cards_layout!

    get blog_posts_path

    assert_response :success
    assert_select "div.post-card", minimum: 1
    assert_select ".cards_layout", count: 1
  end

  test "stream layout should render excerpt with read more when excerpt break is present" do
    @blog.posts.create!(
      title: "Excerpted Stream Post",
      content: "<p>Stream teaser text.</p><p>{{ more }}</p><p>Stream hidden text.</p>",
      status: :published
    )

    get blog_posts_path

    assert_response :success
    assert_includes @response.body, "Stream teaser text."
    assert_not_includes @response.body, "Stream hidden text."
    assert_select ".excerpt-read-more a", text: I18n.t("posts.read_more"), minimum: 1
  end

  test "cards layout should render the excerpt as plain paragraphs inside the card link" do
    @blog.cards_layout!
    @blog.posts.create!(
      title: "Excerpted Card Post",
      content: %(<p><em>Card teaser</em> with <a href="https://example.com">a link</a>.</p><p>{{ more }}</p><p>Card hidden text.</p>),
      status: :published
    )

    get blog_posts_path

    assert_response :success
    assert_select "a.post-card-link .post-card-summary p", text: "Card teaser with a link."
    assert_select ".post-card-summary a", count: 0
    assert_select ".post-card-summary em", count: 0
    assert_not_includes @response.body, "Card hidden text."
  end

  test "cards layout should render the first image above the title" do
    @blog.cards_layout!
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")
    @blog.posts.create!(
      title: "Image Card Post",
      content: %(<p>Some words.</p><action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>),
      status: :published,
      published_at: 30.minutes.ago
    )

    get blog_posts_path

    assert_response :success
    assert_select ".post-card-image img", count: 1
    assert_select ".post-card-summary img", count: 0
  end

  test "cards layout should lazy-load every card image but the first" do
    @blog.cards_layout!
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("tiny.jpg").open, filename: "tiny.jpg", content_type: "image/jpeg")
    posts(:one).open_graph_image.attach(blob)
    posts(:two).open_graph_image.attach(blob)

    get blog_posts_path

    assert_select ".post-card-image img", count: 2
    assert_select ".post-card:first-child .post-card-image img:not([loading])"
    assert_select ".post-card-image img[loading=lazy]", count: 1
  end

  test "cards layout should render a video preview for video-only posts" do
    @blog.cards_layout!
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("video"),
      filename: "clip.mov",
      content_type: "video/quicktime"
    )
    blob.preview_image.attach(io: file_fixture("space.jpg").open, filename: "poster.jpg", content_type: "image/jpeg")
    @blog.posts.create!(
      title: "Video Card Post",
      content: %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>),
      status: :published,
      published_at: 30.minutes.ago
    )

    get blog_posts_path

    assert_response :success
    assert_select ".post-card-image img", minimum: 1
    assert_select "video.post-card-video", count: 0
    assert_not_includes @response.body, "[clip.mov]"
  end

  test "cards layout should render the video until its preview is generated" do
    @blog.cards_layout!
    ActiveStorage::Previewer::VideoPreviewer.stubs(:accept?).returns(true)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("video"),
      filename: "clip.mov",
      content_type: "video/quicktime"
    )
    @blog.posts.create!(
      title: "Video Card Post",
      content: %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>),
      status: :published,
      published_at: 30.minutes.ago
    )

    get blog_posts_path

    assert_response :success
    assert_select "video.post-card-video", count: 1
  end

  test "cards layout should keep text preview for posts with text and video" do
    @blog.cards_layout!
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("video"),
      filename: "clip.mov",
      content_type: "video/quicktime"
    )
    @blog.posts.create!(
      title: "Text and Video Card Post",
      content: %(<p>Visible card text.</p><action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>),
      status: :published,
      published_at: 30.minutes.ago
    )

    get blog_posts_path

    assert_response :success
    assert_includes @response.body, "Visible card text."
    assert_select "video.post-card-video", count: 0
  end

  test "should show email subscription form on index" do
    get blog_posts_path

    assert_response :success
    assert_select "turbo-frame#email_subscriber_form"
  end

  test "should show the blog's own subscription description" do
    @blog.update!(subscription_description: "Letters from the coast, now and then")

    get blog_posts_path

    assert_select ".subscription-description", text: "Letters from the coast, now and then"
  end

  test "should show the default subscription description" do
    get blog_posts_path

    assert_select ".subscription-description", text: I18n.t("email_subscribers.form.subscribe_description.#{@blog.email_delivery_mode}")
  end

  test "should not show email subscription form on index if show_subscription_in_header is false" do
    @blog.update!(
      email_subscriptions_enabled: true,
      show_subscription_in_header: false
    )

    get blog_posts_path

    assert_response :success
    assert_select "turbo-frame#email_subscriber_form", count: 0
  end

  test "should show email subscription form on post show if enabled" do
    @blog.update!(
      email_subscriptions_enabled: true,
      show_subscription_in_footer: true
    )
    post = @blog.posts.visible.first

    get blog_post_path(post.slug)

    assert_response :success
    assert_select "turbo-frame#email_subscriber_form"
  end

  test "should not show email subscription form on post show if show_subscription_in_footer is false" do
    @blog.update!(
      email_subscriptions_enabled: true,
      show_subscription_in_footer: false
    )
    post = @blog.posts.visible.first

    get blog_post_path(post.slug)

    assert_response :success
    assert_select "turbo-frame#email_subscriber_form", count: 0
  end

  test "should not show email subscription form on page show" do
    @blog.update!(
      email_subscriptions_enabled: true,
      show_subscription_in_footer: true
    )

    get blog_post_path(posts(:about).slug)

    assert_response :success
    assert_select "turbo-frame#email_subscriber_form", count: 0
  end

  test "show should emit the post slug on the body element" do
    post = @blog.posts.visible.first

    get blog_post_path(post.slug)

    assert_response :success
    assert_select "body[data-slug=?]", post.slug
  end

  test "index should not emit a slug on the body element" do
    get blog_posts_path

    assert_response :success
    assert_select "body[data-slug]", count: 0
  end

  test "show should render full content without excerpt marker" do
    post = @blog.posts.create!(
      title: "Excerpted Show Post",
      content: "<p>Show teaser text.</p><p>{{ more }}</p><p>Show full text.</p>",
      status: :published
    )

    get blog_post_path(post.slug)

    assert_response :success
    assert_includes @response.body, "Show teaser text."
    assert_includes @response.body, "Show full text."
    assert_not_includes @response.body, "{{ more }}"
  end

  test "show should render a collapsible details section" do
    post = @blog.posts.create!(
      title: "Collapsible Show Post",
      content: "<details open><summary>Read more</summary><p>Hidden detail.</p></details>",
      status: :published
    )

    get blog_post_path(post.slug)

    assert_response :success
    assert_select "details[open] > summary", text: "Read more"
    assert_select "details > p", text: "Hidden detail."
  end

  test "should treat app as a post slug on blog subdomains" do
    post = @blog.posts.create!(
      title: "App slug",
      content: "This is a post at /app",
      slug: "app",
      status: :published,
      published_at: Time.current
    )

    get "/app"

    assert_response :success
    assert_equal post, assigns(:post)
  end

  test "should treat app as a post slug on custom domains" do
    blog = blogs(:annie)
    post = blog.posts.create!(
      title: "Custom domain app slug",
      content: "This is a custom domain post at /app",
      slug: "app",
      status: :published,
      published_at: Time.current
    )
    host! blog.custom_domain

    get "/app"

    assert_response :success
    assert_equal post, assigns(:post)
  end

  test "should return not found for app path on custom domains without matching slug" do
    host! blogs(:annie).custom_domain

    get "/app"

    assert_response :not_found
  end

  test "should render image attachments without action text wrappers on post show" do
    post = create_content_with_attachment(
      blog: @blog,
      title: "Image Post",
      caption: "Post caption"
    )

    get blog_post_path(post.slug)

    assert_response :success
    assert_includes @response.body, "<figure"
    assert_includes @response.body, "<img"
    assert_includes @response.body, "Post caption"
    assert_not_includes @response.body, "action-text-attachment"
  end

  test "should render image attachments without action text wrappers on page show" do
    page = create_content_with_attachment(
      blog: @blog,
      title: "Image Page",
      caption: "Page caption",
      is_page: true
    )

    get blog_post_path(page.slug)

    assert_response :success
    assert_includes @response.body, "<figure"
    assert_includes @response.body, "<img"
    assert_includes @response.body, "Page caption"
    assert_not_includes @response.body, "action-text-attachment"
  end

  test "should include no-follow meta tag for hidden posts" do
    get blog_post_path(posts(:joel_hidden).slug)

    assert_response :success
    assert_select 'meta[name="robots"][content="noindex, nofollow"]'
  end

  test "should not include no-follow meta tag for visible posts" do
    post = @blog.posts.visible.first

    get blog_post_path(post.slug)

    assert_response :success
    assert_select 'meta[name="robots"][content="noindex, nofollow"]', count: 0
  end

  test "should allow @ prefix and redirect to :name path" do
    host! Rails.application.config.x.domain

    get "/@#{@blog.subdomain}"

    assert_redirected_to "http://example.com/#{@blog.subdomain}"
  end

  test "should redirect from :name path to subdomain" do
    host! Rails.application.config.x.domain

    get "/#{@blog.subdomain}/#{posts(:one).slug}"

    assert_redirected_to "http://#{@blog.subdomain}.example.com/#{posts(:one).slug}"
  end

  test "should not treat assets as a blog name" do
    host! Rails.application.config.x.domain

    get "/assets"

    assert_response :not_found
  end

  test "should redirect to root if blog not found" do
    host_subdomain! "nope"

    get blog_posts_path
    assert_redirected_to "http://example.com/"
  end

  test "should redirect to root if blog is discarded" do
    @blog.discard!

    get blog_posts_path
    assert_redirected_to "http://example.com/"
  end

  test "should redirect to root if user is unverified" do
    @blog = blogs(:elliot)
    host_subdomain! @blog.subdomain

    get blog_posts_path
    assert_redirected_to "http://example.com/"
  end

  test "should redirect to root if user is discarded" do
    @blog.user.discard!

    get blog_posts_path
    assert_redirected_to "http://example.com/"
  end

  ## RSS

  test "should use blog bio as RSS channel description when present" do
    @blog.update!(bio: "A blog about Ruby and Rails")

    get rss_feed_path(@blog)

    assert_response :success
    doc = Nokogiri::XML(@response.body)
    description = doc.xpath("//channel/description").text
    assert_equal "A blog about Ruby and Rails", description
  end

  test "should fall back to default RSS channel description when bio is blank" do
    @blog.bio = nil
    @blog.save!

    get rss_feed_path(@blog)

    assert_response :success
    doc = Nokogiri::XML(@response.body)
    description = doc.xpath("//channel/description").text
    assert_equal "Latest posts from #{@blog.display_name}", description
  end

  test "should exclude hidden posts from RSS feed" do
    # Create a hidden post
    hidden_post = @blog.posts.create!(
      title: "Hidden Post",
      content: "This is hidden content",
      hidden: true,
      status: :published,
      published_at: 1.hour.ago
    )

    # Create a public post for comparison
    public_post = @blog.posts.create!(
      title: "Public Post",
      content: "This is public content",
      hidden: false,
      status: :published,
      published_at: 30.minutes.ago
    )

    get rss_feed_path(@blog)

    assert_response :success

    # Check that the hidden post is not in the RSS feed
    assert_not @response.body.include?("Hidden Post")
    assert_not @response.body.include?("This is hidden content")

    # Check that the public post is in the RSS feed
    assert @response.body.include?("Public Post")
    assert @response.body.include?("This is public content")
  end

  test "a link post's RSS item links to its link URL and keeps its permalink as the guid" do
    post = @blog.posts.visible.titled("true").first
    post.update!(link_url: "https://example.com/article")

    get rss_feed_path(@blog)

    item = Nokogiri::XML(@response.body).xpath("//item[title=$title]", nil, title: post.title).first
    assert_equal "https://example.com/article", item.at_xpath("link").text
    assert_equal post_url(post), item.at_xpath("guid").text
    assert_includes item.at_xpath("description").text, %(🔗 <a href="#{post_url(post)}">#{post_url(post)}</a>)
  end

  test "should redirect from old /name.rss to subdomain RSS feed" do
    host! Rails.application.config.x.domain

    get "/#{@blog.subdomain}.rss"

    assert_redirected_to "http://#{@blog.subdomain}.example.com/feed.xml"
  end

  test "should render plain text posts as html in RSS feed" do
    @blog = blogs(:vivian)
    host_subdomain! @blog.subdomain

    get rss_feed_path(@blog)

    assert_response :success

    xml = Nokogiri::XML(@response.body)
    cdata_content = xml.xpath("//item/description").first.children.find { |n| n.cdata? }.content

    assert_includes cdata_content, "<p>This is my first post.</p>"
  end

  test "should strip excerpt marker from RSS feed while keeping full content" do
    @blog.posts.create!(
      title: "Excerpted RSS Post",
      content: "<p>RSS teaser text.</p><p>{{ more }}</p><p>RSS full text.</p>",
      status: :published,
      published_at: 30.minutes.ago
    )

    get rss_feed_path(@blog)

    assert_response :success

    xml = Nokogiri::XML(@response.body)
    cdata_content = xml.xpath("//item[title='Excerpted RSS Post']/description").first.children.find { |n| n.cdata? }.content

    assert_includes cdata_content, "RSS teaser text."
    assert_includes cdata_content, "RSS full text."
    assert_not_includes cdata_content, "{{ more }}"
  end

  test "should render image attachments without action text wrappers in RSS feed" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )
    @blog.posts.create!(
      title: "Image Feed Post",
      content: %(<p>Hello</p><action-text-attachment sgid="#{blob.attachable_sgid}" caption="RSS caption"></action-text-attachment>),
      status: :published,
      published_at: 30.minutes.ago
    )

    get rss_feed_path(@blog)

    assert_response :success

    xml = Nokogiri::XML(@response.body)
    item = xml.xpath("//item[title='Image Feed Post']").first
    assert_not_nil item, "Image Feed Post should be in RSS feed"

    cdata_content = item.xpath("description").first.children.find { |node| node.cdata? }.content
    assert_includes cdata_content, "<figure"
    assert_includes cdata_content, "<img"
    assert_includes cdata_content, "RSS caption"
    assert_not_includes cdata_content, "action-text-attachment"
  end

  test "should map RSS feed aliases to index" do
    get "/feed.xml"

    assert_response :success
    assert_equal "application/rss+xml; charset=utf-8", @response.content_type

    get "/feed"

    assert_response :success
    assert_equal "application/rss+xml; charset=utf-8", @response.content_type
  end

  test "should display times in blog timezone in RSS feed" do
    post_time = 1.minute.ago

    @blog.user.update!(timezone: "America/New_York")
    @blog.posts.create!(
      published_at: post_time,
      status: "published",
      content: "Test post content"
    )

    get rss_feed_path(@blog)

    assert_response :success

    doc = Nokogiri::XML(@response.body)
    pub_date = doc.xpath("//item/pubDate").first.text
    assert_match(/-0[45]00$/, pub_date, "pubDate should include EST/EDT timezone offset")

    expected_time_in_timezone = post_time.in_time_zone("America/New_York")
    expected_hour = expected_time_in_timezone.strftime("%H")
    expected_minute = expected_time_in_timezone.strftime("%M")
    assert_match(/#{expected_hour}:#{expected_minute}:/, pub_date, "pubDate should show correct time in blog timezone")

    title = doc.xpath("//item/title").first.text
    expected_time_string = expected_time_in_timezone.to_formatted_s(:long)
    assert_match(/^@#{@blog.subdomain} - /, title, "Title should start with @subdomain - ")
    assert_includes title, expected_time_string, "Title should include the formatted local time"
  end

  test "should include tags as RSS categories in RSS feed" do
    post = @blog.posts.create!(
      title: "Tagged Post",
      content: "Post with tags",
      status: "published",
      tags_string: "ruby, rails, web-development"
    )

    get rss_feed_path(@blog)

    assert_response :success

    doc = Nokogiri::XML(@response.body)

    # Find the specific item for our tagged post by link (using slug)
    item = doc.xpath("//item[contains(link, '#{post.slug}')]").first
    assert_not_nil item, "Tagged Post should be in RSS feed"

    # Get categories only for this specific item
    categories = item.xpath("category").map(&:text)

    assert_includes categories, "ruby"
    assert_includes categories, "rails"
    assert_includes categories, "web-development"
    assert_equal 3, categories.count
  end

  # Custom domains

  test "should set canonical_url to custom domain on blog home" do
    @blog = blogs(:annie)
    host! @blog.custom_domain

    get "/"

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "http://#{@blog.custom_domain}/"
  end

  test "should set canonical_url to custom domain on posts list" do
    @blog = blogs(:annie)
    host! @blog.custom_domain

    get "/posts"

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "http://#{@blog.custom_domain}/posts"
  end

  test "should redirect to pagecord home page for unrecognised custom domain" do
    post = posts(:four)

    get "/#{post.slug}", headers: { "HOST" => "gadzooks.com" }

    assert_redirected_to "http://example.com/"
  end

  test "should redirect from default domain post to custom domain post" do
    @blog = blogs(:annie)
    host! "#{@blog.subdomain}.example.com"
    post = @blog.posts.visible.first

    get "/#{post.slug}"

    assert_redirected_to "http://#{post.blog.custom_domain}/#{post.slug}"
  end

  test "should not redirect from default domain to custom domain after grace period" do
    @blog = blogs(:annie)
    @blog.user.subscription.update!(next_billed_at: (Subscribable::CUSTOM_DOMAIN_GRACE_PERIOD + 1).days.ago)
    host! "#{@blog.subdomain}.example.com"
    post = @blog.posts.visible.first

    get "/#{post.slug}"

    assert_response :success
  end

  test "should redirect from lapsed custom domain to default domain after grace period" do
    @blog = blogs(:annie)
    @blog.user.subscription.update!(next_billed_at: (Subscribable::CUSTOM_DOMAIN_GRACE_PERIOD + 1).days.ago)
    host! @blog.custom_domain
    post = @blog.posts.visible.first

    get "/#{post.slug}"

    assert_redirected_to "http://#{@blog.subdomain}.example.com/#{post.slug}"
  end

  test "should redirect from www variant to canonical custom domain" do
    @blog = blogs(:annie)
    @blog.update!(custom_domain: "example.blog")
    host! "www.example.blog"
    post = @blog.posts.visible.first

    get "/#{post.slug}"

    assert_redirected_to "http://example.blog/#{post.slug}"
  end

  test "should redirect from root domain to www variant when canonical domain is www" do
    @blog = blogs(:annie)
    @blog.update!(custom_domain: "www.example.blog")
    host! "example.blog"
    post = @blog.posts.visible.first

    get "/#{post.slug}"

    assert_redirected_to "http://www.example.blog/#{post.slug}"
  end

  test "should not redirect when on canonical custom domain" do
    @blog = blogs(:annie)
    host! @blog.custom_domain
    post = @blog.posts.visible.first

    get "/#{post.slug}"

    assert_response :success
  end

  test "should redirect to last page on pagy overflow" do
    get blog_posts_path(page: 999)

    assert_redirected_to blog_posts_path(page: 1)
  end

  test "should handle malformed page parameter gracefully" do
    get blog_posts_path(page: "\"><h1>Cortex</h1>2")

    assert_response :success
  end

  test "should set the canonical_url to the page URL by default" do
    post = @blog.posts.visible.first

    get post_path(post)

    assert_response :success
    assert_select "link[rel=canonical][href=?]", post_url(post)
  end

  test "should set the canonical_url to the custom URL if present" do
    post = @blog.posts.visible.first
    post.update!(canonical_url: "https://myblog.net")

    get blog_post_path(post.slug)

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "https://myblog.net"
  end

  test "a link post's title links to its link URL" do
    post = @blog.posts.visible.titled("true").first
    post.update!(link_url: "https://example.com/article")

    get post_path(post)

    assert_select "article.link-post a.post-title-link[href=?]", "https://example.com/article"
    assert_select "a.post-title-link.u-url", count: 0
    assert_select "footer a.post-date.u-url[href=?]", post_path(post)
    assert_select "link[rel=canonical][href=?]", post_url(post)
  end

  test "a link post's title opens in a new tab when external links do" do
    @blog.update!(external_links_in_new_tab: true)
    post = @blog.posts.visible.titled("true").first
    post.update!(link_url: "https://example.com/article")

    get post_path(post)

    assert_select "a.post-title-link[href=?][target=\"_blank\"][rel=\"noopener\"]", "https://example.com/article"
  end

  test "should emit BlogPosting structured data on a post page" do
    post = @blog.posts.visible.first

    get post_path(post)

    assert_response :success
    data = structured_data_from_response
    assert_equal "BlogPosting", data["@type"]
    assert_equal post.title, data["headline"]
    assert_equal post_url(post), data["url"]
    assert_equal post.published_at.iso8601, data["datePublished"]
    assert_equal @blog.display_name, data.dig("author", "name")
  end

  test "should emit WebSite structured data on the blog index" do
    get blog_posts_path

    assert_response :success
    data = structured_data_from_response
    assert_equal "WebSite", data["@type"]
    assert_equal blog_home_url(@blog), data["url"]
  end

  test "should emit valid structured data when the blog title contains a backslash" do
    @blog.update!(title: 'Notes on C:\\paths and "quotes"')

    get post_path(@blog.posts.visible.first)

    assert_response :success
    assert_equal "BlogPosting", structured_data_from_response["@type"]
  end

  test "should set the canonical_url to the blog home without query params" do
    get blog_posts_path(ref: "example.com")

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "http://#{@blog.subdomain}.example.com/"
  end

  test "should set the canonical_url to /posts on the posts list page" do
    get blog_posts_list_path

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "http://#{@blog.subdomain}.example.com/posts"
  end

  test "should set the canonical_url to /posts without tag query params" do
    get blog_posts_list_path(tag: "nerd")

    assert_response :success
    assert_select "link[rel=canonical][href=?]", "http://#{@blog.subdomain}.example.com/posts"
  end

  test "should render the tag list when the tag is sent as raw UTF-8 bytes" do
    get blog_posts_list_path, env: { "QUERY_STRING" => "tag=spo\xC5\x82ecze\xC5\x84stwo".b }

    assert_response :success
    assert_equal [ "społeczeństwo" ], assigns(:current_tags)
    assert_select "meta[property='og:url'][content=?]", "http://#{@blog.subdomain}.example.com/posts?tag=spo%C5%82ecze%C5%84stwo"
  end

  test "should redirect trailing slash on post URL to non-trailing slash version" do
    post = @blog.posts.visible.first

    get "/#{post.slug}/"

    assert_redirected_to "http://#{@blog.subdomain}.example.com/#{post.slug}"
    assert_equal 301, @response.status
  end

  test "should redirect trailing slash on /posts to non-trailing slash version" do
    get "/posts/"

    assert_redirected_to "http://#{@blog.subdomain}.example.com/posts"
    assert_equal 301, @response.status
  end

  test "should preserve query strings when redirecting trailing slash" do
    post = @blog.posts.visible.first

    get "/#{post.slug}/?utm_source=feed&utm_medium=rss"

    assert_redirected_to "http://#{@blog.subdomain}.example.com/#{post.slug}?utm_source=feed&utm_medium=rss"
    assert_equal 301, @response.status
  end

  test "should prevent unreviewed free blogs from being indexed" do
    @blog = blogs(:vivian)
    @blog.update!(reviewed_at: nil)
    host_subdomain! @blog.subdomain

    get blog_posts_path

    assert_not @blog.user.subscribed?
    assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
  end

  test "should keep an unreviewed free blog's feed out of search" do
    @blog = blogs(:vivian)
    @blog.update!(reviewed_at: nil)
    host_subdomain! @blog.subdomain

    get blog_posts_path(format: :rss)

    assert_response :success
    assert_equal "noindex, nofollow", response.headers["X-Robots-Tag"]
  end

  test "should not prevent unreviewed subscribed blogs from being indexed" do
    @blog.update!(reviewed_at: nil)

    get blog_posts_path

    assert @blog.user.subscribed?
    assert_nil response.headers["X-Robots-Tag"]
  end

  test "should insert author attribution into the head" do
    get blog_post_path(@blog.posts.visible.first.slug)

    assert_response :success
    assert_select 'meta[name="fediverse:creator"][content="@joel@pagecord.com"]', count: 0

    @blog.update!(fediverse_author_attribution: "@joel@pagecord.com")

    get blog_post_path(@blog.posts.visible.first.slug)

    assert_response :success
    assert_select 'meta[name="fediverse:creator"][content="@joel@pagecord.com"]'
  end

  test "should include rel='me' links for social navigation items" do
    blog = blogs(:saul)
    host_subdomain! blog.subdomain

    get blog_posts_path

    assert_select "link[rel=\"me\"]", count: 4
    assert_select "link[rel=\"me\"][href=\"https://mas.to/@saul\"]"
    assert_select "link[rel=\"me\"][href=\"https://github.com/saul\"]"
    assert_select "link[rel=\"me\"][href=\"mailto:saul@example.com\"]"
    assert_select "link[rel=\"me\"][href=\"https://x.com/saul\"]"
  end

  test "should include rel='me' link for any social profile platform" do
    # joel's only social navigation item is Bluesky
    get blog_posts_path

    assert_select "link[rel=\"me\"][href=\"https://bsky.app/profile/joel.example.com\"]"
  end

  test "should not include rel='me' link if no social navigation items are present" do
    @blog.social_navigation_items.destroy_all

    get blog_posts_path

    assert_select "link[rel=\"me\"]", count: 0
  end

  test "should render the search navigation item for a free blog" do
    blog = blogs(:vivian)
    blog.navigation_items.create!(type: "SearchNavigationItem")
    host_subdomain! blog.subdomain

    get blog_posts_path

    assert_select "nav a[href=?]", "/search"
  end

  test "should render a custom link's icon beside its label, or alone and labelled for screen readers" do
    navigation_items(:joel_custom).update!(icon_svg: '<svg viewBox="0 0 24 24"><path d="M0 0h24v24H0z"/></svg>')

    get blog_posts_path
    assert_select "nav a[href=\"/posts\"]:not([aria-label])", text: "Posts" do
      assert_select "svg path"
    end

    navigation_items(:joel_custom).update!(show_label: false)

    get blog_posts_path
    assert_select "nav a[href=\"/posts\"][aria-label=\"Posts\"]", text: "" do
      assert_select "svg path"
    end
  end

  test "should render a social link as its icon, labelled for screen readers" do
    get blog_posts_path

    assert_select "nav a.social-link[href=?][aria-label=Bluesky]", "https://bsky.app/profile/joel.example.com", text: "" do
      assert_select "svg"
    end
  end

  test "should open external navigation links in a new tab when enabled" do
    @blog.update!(external_links_in_new_tab: true)

    get blog_posts_path

    assert_select "nav a[href=?][target=\"_blank\"][rel=\"noopener\"]", "https://bsky.app/profile/joel.example.com"
    assert_select "nav a[href=?]:not([target])", "/posts"
  end

  test "should leave navigation links in the same tab when disabled" do
    get blog_posts_path

    assert_select "nav a[href=?]:not([target])", "https://bsky.app/profile/joel.example.com"
  end

  test "should open external bio links in a new tab when enabled" do
    @blog.update!(bio: "<p>Visit https://example.org</p>", external_links_in_new_tab: true)

    get blog_posts_path

    assert_select ".bio a[href=?][target=\"_blank\"][rel=\"noopener\"]", "https://example.org"
  end

  test "should leave bio links in the same tab when disabled" do
    @blog.update!(bio: "<p>Visit https://example.org</p>")

    get blog_posts_path

    assert_select ".bio a[href=?]:not([target])", "https://example.org"
  end

  test "should render avatar favicon when blog has an avatar" do
    @blog.avatar.attach(
      io: File.open(Rails.root.join("test/fixtures/files/avatar.png")),
      filename: "avatar.png",
      content_type: "image/png"
    )

    get blog_posts_path

    assert_select "link[rel='apple-touch-icon'][href*='avatar']"
    assert_select "link[rel='icon'][href*='avatar']"
  end

  test "should render default favicon when blog has no avatar" do
    @blog.avatar.purge if @blog.avatar.attached?

    get blog_posts_path

    assert_select "link[rel='apple-touch-icon'][href*='/apple-touch-icon']"
    assert_select "link[rel='icon'][type='image/svg+xml'][href*='/favicon']"
  end

  test "should render upvotes for a subscriber" do
    get blog_posts_path

    assert_response :success
    assert_select "button.upvote"
    # A GET-shaped href to the POST-only upvotes route draws 404s from browsers
    # following the link, so the button must never be an anchor.
    assert_select "a[href*='/upvotes']", false
  end

  test "should render upvotes for a non-subscriber" do
    @blog = blogs(:vivian)
    host_subdomain! "vivian"

    get blog_posts_path

    assert_response :success
    assert_select "button.upvote"
  end

  test "should not render upvotes if show_upvotes is false" do
    @blog.update!(show_upvotes: false)

    get blog_posts_path

    assert_response :success
    assert_select "button.upvote", count: 0
  end

  test "post published_at is stored and rendered correctly in UTC" do
    user = users(:joel)
    user.update!(timezone: "Hawaii")

    Time.use_zone(user.timezone) do
      midnight_in_hawaii = Time.zone.parse("2025-05-11 00:00:00")
      post = user.blog.posts.create!(
        content: "Time Zone Test",
        published_at: midnight_in_hawaii
      )

      # middnight_in_hawaii is 10:00 UTC
      assert_equal Time.utc(2025, 5, 11, 10), post.published_at
    end

    get blog_post_path(Post.last.slug)

    assert_select "time[datetime='2025-05-11T10:00:00Z']"
  end

  test "title layout should render datetime not just date" do
    @blog.title_layout!
    post = posts(:one)

    get blog_posts_path

    assert_response :success
    # Should render full datetime with time component (19:45), not midnight
    assert_select "time[datetime$='T19:45:00Z']"
  end

  test "cards layout should render datetime not just date" do
    @blog.cards_layout!
    post = posts(:one)

    get blog_posts_path

    assert_response :success
    # Should render full datetime with time component (19:45), not midnight
    assert_select "time[datetime$='T19:45:00Z']"
  end

  test "should show pagecord branding" do
    get blog_posts_path

    assert_response :success
    assert_select "footer a[id=brand][aria-label='Pagecord Home'] svg", count: 1
  end

  test "should hide pagecord branding when show_branding off" do
    @blog.update!(show_branding: false)

    get blog_posts_path

    assert_response :success
    assert_select "footer a[id=brand]", count: 0
  end

  test "should only import font corresponding to theme" do
    get blog_posts_path

    assert_response :success
    assert_select "link[href*='ibm-plex-mono']", count: 0
    assert_select "link[href*='lora']", count: 0
    assert_select "link[href*='inter']", minimum: 1

    @blog.update!(font: "mono")

    get blog_posts_path

    assert_response :success
    assert_select "link[href*='ibm-plex-mono']", minimum: 1
    assert_select "link[href*='lora']", count: 0
    assert_select "link[href*='inter']", count: 0
  end

  test "should render google site verification meta tag when present" do
    @blog.update!(google_site_verification: "GzmHXW-PA_FXh29Dp31_cgsIx6ZY_h9OgR6r8DZ0I44")

    get blog_posts_path

    assert_response :success
    assert_select "meta[name='google-site-verification'][content='GzmHXW-PA_FXh29Dp31_cgsIx6ZY_h9OgR6r8DZ0I44']", count: 1
  end

  test "should not render google site verification meta tag when blank" do
    @blog.update!(google_site_verification: "")

    get blog_posts_path

    assert_response :success
    assert_select "meta[name='google-site-verification']", count: 0
  end

  # Tag filtering tests

  test "should filter posts by tag" do
    get blog_posts_path(tag: "photography")

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_includes @response.body, posts(:two).title
    assert_not_includes @response.body, posts(:embeds).title
  end

  test "should show all posts when no tag filter is applied" do
    get blog_posts_path

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_includes @response.body, posts(:embeds).title
  end

  test "should show tag filter indicator when filtering" do
    get blog_posts_path(tag: "photography")

    assert_response :success
    assert_select "p", text: /Posts tagged with/
    assert_select "a.tag-filter-clear[href='#{blog_posts_list_path}']", text: "Show all posts"
    assert_select "a.tag-filter-rss", text: /RSS/
  end

  test "should show no posts message when tag has no matches" do
    get blog_posts_path(tag: "nonexistent")

    assert_response :success
    assert_select "p", text: /No posts found/
    assert_select "a[href='#{blog_posts_path}']", text: "View all posts"
  end

  test "should filter posts by multiple comma-separated tags using OR" do
    get blog_posts_path(tag: "photography,technology")

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_includes @response.body, posts(:photography_and_tech).title
    assert_not_includes @response.body, posts(:embeds).title
  end

  test "should filter RSS feed by multiple comma-separated tags using OR" do
    get blog_feed_xml_path(tag: "photography,technology")

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_includes @response.body, posts(:photography_and_tech).title
    assert_not_includes @response.body, posts(:embeds).title
  end

  test "should filter RSS feed by without_tag excluding matching posts" do
    get blog_feed_xml_path(without_tag: "photography")

    assert_response :success
    assert_not_includes @response.body, posts(:one).title
    assert_not_includes @response.body, posts(:two).title
    assert_not_includes @response.body, posts(:photography_and_tech).title
  end

  test "should filter RSS feed by multiple comma-separated without_tag using OR" do
    get blog_feed_xml_path(without_tag: "technology")

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_includes @response.body, posts(:two).title
    assert_not_includes @response.body, posts(:photography_and_tech).title
  end

  test "should filter RSS feed by language" do
    get blog_feed_xml_path(lang: "en")

    assert_response :success
    assert_includes @response.body, posts(:one).title # nil locale inherits blog default (en)
    assert_not_includes @response.body, posts(:joel_spanish).title
  end

  test "should filter RSS feed by non-blog language" do
    get blog_feed_xml_path(lang: "es")

    assert_response :success
    assert_includes @response.body, posts(:joel_spanish).title
    assert_not_includes @response.body, posts(:one).title
  end

  test "should filter posts with title=true" do
    get blog_posts_path(title: "true")

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_not_includes @response.body, posts(:joel_titleless).slug
  end

  test "should filter posts with title=false" do
    get blog_posts_path(title: "false")

    assert_response :success
    assert_includes @response.body, posts(:joel_titleless).slug
    assert_not_includes @response.body, posts(:one).title
  end

  test "should filter RSS feed with title=true" do
    get blog_feed_xml_path(title: "true")

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_not_includes @response.body, posts(:joel_titleless).slug
  end

  test "should filter posts with link_posts=false" do
    posts(:one).update!(link_url: "https://example.com/article")

    get blog_posts_path(link_posts: "false")

    assert_response :success
    assert_select ".tag-filter-notice p", text: "Posts that aren't link posts"
    assert_not_includes @response.body, posts(:one).title
    assert_includes @response.body, posts(:joel_titleless).slug
  end

  test "should filter RSS feed with link_posts=false" do
    posts(:one).update!(link_url: "https://example.com/article")

    get blog_feed_xml_path(link_posts: "false")

    assert_response :success
    assert_not_includes @response.body, posts(:one).title
    assert_includes @response.body, posts(:joel_titleless).slug
  end

  test "should combine tag and title filters" do
    get blog_posts_path(tag: "photography", title: "true")

    assert_response :success
    assert_includes @response.body, posts(:one).title
    assert_not_includes @response.body, posts(:joel_titleless).slug
    assert_not_includes @response.body, posts(:embeds).title
  end

  test "should use correct page size for different layouts" do
    # Test stream layout (default)
    @blog.stream_layout!
    get blog_posts_path
    assert_response :success
    pagy = assigns(:pagy)
    assert_equal 15, pagy.limit

    # Test title layout
    @blog.title_layout!
    get blog_posts_path
    assert_response :success
    pagy = assigns(:pagy)
    assert_equal 100, pagy.limit

    # Test cards layout
    @blog.cards_layout!
    get blog_posts_path
    assert_response :success
    pagy = assigns(:pagy)
    assert_equal 15, pagy.limit
  end

  test "should not show future posts" do
    post = @blog.posts.create!(
      title: "Future Post",
      content: "This is future content",
      status: "published",
      published_at: 1.hour.from_now
    )

    get blog_post_path(post.slug)
    assert_response :not_found
  end

  test "should not show draft posts" do
    get blog_post_path(posts(:joel_draft).slug)
    assert_response :not_found
  end

  test "should set locale based on blog setting" do
    @blog.update!(locale: "es")

    get blog_posts_path

    assert_equal "es", I18n.locale.to_s
    assert_response :success
  end

  test "should render blog 404 template for non-existent post" do
    get blog_post_path("non-existent-slug")

    assert_response :not_found
    assert_template "blogs/errors/not_found"
    assert_template layout: "blog"
  end

  test "should return 404 for null byte injection attempts" do
    get "/test-post%00"

    assert_response :not_found
    assert_template "blogs/errors/not_found"
    assert_template layout: "blog"
  end

  test "should return 404 for CRLF injection attempts in slug" do
    get "/test-post%0D%0A"

    assert_response :not_found
    assert_template "blogs/errors/not_found"
    assert_template layout: "blog"
  end

  test "should return 404 for CRLF injection attempts in query params" do
    get blog_posts_path(tag: "test\r\nSet-Cookie: malicious=true")

    assert_response :not_found
    assert_template "blogs/errors/not_found"
    assert_template layout: "blog"
  end

  test "should render blog 404 template for unmatched routes" do
    get "/wp-json/activitypub/1.0/actors/-1/inbox"

    assert_response :not_found
    assert_template "blogs/errors/not_found"
    assert_template layout: "blog"
  end

  test "should handle unmatched XML routes with proper 404" do
    get "/some/random/path.xml"

    assert_response :not_found
    assert_equal "", @response.body
  end

  # Home page tests

  test "should show home page instead of posts index when home page is set" do
    page = posts(:about)
    @blog.update!(home_page_id: page.id)

    get blog_posts_path

    assert_response :success
    assert_equal page, assigns(:post)
    assert_template "blogs/posts/show"
  end

  test "should redirect the home page's own slug to the blog root" do
    page = posts(:about)
    @blog.update!(home_page_id: page.id)

    get blog_post_path(page.slug)

    assert_redirected_to blog_posts_path
    assert_response :moved_permanently
  end

  test "should set canonical_url to root when custom home page is rendered" do
    page = posts(:about)
    @blog.update!(home_page_id: page.id)

    get blog_posts_path

    assert_select "link[rel=canonical][href=?]", "http://#{@blog.subdomain}.example.com/"
  end

  test "should show home page whatever the Accept header" do
    @blog.update!(home_page_id: posts(:about).id)

    [ "*/*", "application/rss+xml" ].each do |accept|
      get blog_posts_path, headers: { "Accept" => accept }

      assert_template "blogs/posts/show"
      assert_equal "text/html; charset=utf-8", @response.content_type
    end
  end

  test "should still show RSS feed when home page is set" do
    @blog.update!(home_page_id: posts(:about).id)

    get rss_feed_path(@blog)

    assert_response :success
    assert_equal "application/rss+xml; charset=utf-8", @response.content_type
    assert_not_nil assigns(:posts)
  end

  test "should show posts index when home page is draft" do
    @blog.update!(home_page_id: posts(:draft_page).id)

    get blog_posts_path

    assert_response :success
    assert_not_nil assigns(:posts)
    assert_template "blogs/posts/index"
  end

  # data-tags attribute tests

  test "stream layout should include data-tags on tagged posts" do
    get blog_posts_path

    assert_response :success
    assert_select "div.post-stream-item[data-tags='photography']", minimum: 1
  end

  test "stream layout should not include data-tags on untagged posts" do
    get blog_posts_path

    assert_response :success
    # embeds fixture has no tags
    assert_select "div.post-stream-item[data-tags]", count: @blog.posts.visible.select { |p| p.tag_list.present? }.count
  end

  test "cards layout should include data-tags on tagged posts" do
    @blog.cards_layout!

    get blog_posts_path

    assert_response :success
    assert_select "div.post-card[data-tags='photography']", minimum: 1
  end

  test "title layout should include data-tags on tagged posts" do
    @blog.title_layout!

    get blog_posts_path

    assert_response :success
    assert_select "div.post-row[data-tags='photography']", minimum: 1
  end

  test "show page should not include data-tags on untagged post" do
    post = posts(:embeds) # no tags

    get blog_post_path(post.slug)

    assert_response :success
    assert_select "div[data-tags]", count: 0
  end

  test "data-tags should include multiple tags space-separated" do
    post = posts(:photography_and_tech) # tag_list: [photography, technology]

    get blog_post_path(post.slug)

    assert_response :success
    assert_select "div[data-tags='photography technology']"
  end

  # Cache header tests

  test "should set cache headers on default domain in production" do
    Rack::Attack.cache.store.clear
    Rails.stubs(:env).returns(ActiveSupport::EnvironmentInquirer.new("production"))
    ENV.stubs(:[]).with("CLOUDFLARE_ZONE_ID").returns("zone123")
    ENV.stubs(:[]).with("CLOUDFLARE_API_TOKEN").returns("token123")
    ENV.stubs(:[]).with(Not(equals("CLOUDFLARE_ZONE_ID") | equals("CLOUDFLARE_API_TOKEN"))).returns(nil)

    get blog_posts_path

    assert_response :success
    assert_equal @blog.subdomain, @response.headers["Cache-Tag"]
    assert_includes @response.headers["Cache-Control"], "s-maxage="
  end

  test "should show the posts folder as HTML whatever the Accept header" do
    @blog.update!(post_url_format: "prefix", post_url_prefix: "notes")

    get "/notes", headers: { "Accept" => "application/rss+xml" }

    assert_equal "text/html; charset=utf-8", @response.content_type
  end

  test "should not set cache headers while a flash message is waiting" do
    Rack::Attack.cache.store.clear
    post email_subscribers_path, params: { email_subscriber: { email: "reader@example.com" } }
    assert flash.any?

    Rails.stubs(:env).returns(ActiveSupport::EnvironmentInquirer.new("production"))
    ENV.stubs(:[]).with("CLOUDFLARE_ZONE_ID").returns("zone123")
    ENV.stubs(:[]).with("CLOUDFLARE_API_TOKEN").returns("token123")
    ENV.stubs(:[]).with(Not(equals("CLOUDFLARE_ZONE_ID") | equals("CLOUDFLARE_API_TOKEN"))).returns(nil)

    get blog_posts_path

    assert_response :success
    assert_nil @response.headers["Cache-Tag"]
  end

  test "should not set cache headers on custom domain in production" do
    Rack::Attack.cache.store.clear
    @blog = blogs(:annie)
    host! @blog.custom_domain

    Rails.stubs(:env).returns(ActiveSupport::EnvironmentInquirer.new("production"))
    ENV.stubs(:[]).with("CLOUDFLARE_ZONE_ID").returns("zone123")
    ENV.stubs(:[]).with("CLOUDFLARE_API_TOKEN").returns("token123")
    ENV.stubs(:[]).with(Not(equals("CLOUDFLARE_ZONE_ID") | equals("CLOUDFLARE_API_TOKEN"))).returns(nil)

    get "/"

    assert_response :success
    assert_nil @response.headers["Cache-Tag"]
    assert_not_includes(@response.headers["Cache-Control"] || "", "s-maxage")
  end

  test "should not render the reply button for a free blog" do
    blog = blogs(:vivian)
    blog.update!(reply_by_email: true)
    host_subdomain! blog.subdomain

    get blog_post_path(blog.posts.visible.first.slug)

    assert_select ".reply-by-email", count: 0
  end

  test "should render the custom footer for a lapsed subscriber" do
    blog = blogs(:joel)
    blog.user.subscription.update!(next_billed_at: 1.day.ago)
    blog.update!(custom_footer_html: %(<a href="https://example.com">Example</a>))

    get blog_posts_path

    assert_select ".custom-footer a[href=?]", "https://example.com"
  end

  test "should not render post navigation by default" do
    get post_path(posts(:two))

    assert_response :success
    assert_select ".post-navigation", count: 0
  end

  test "should render post navigation when enabled" do
    @blog.update!(show_post_navigation: true)

    get post_path(posts(:two))

    assert_response :success
    assert_select ".post-navigation[role=navigation]", count: 1
    assert_select ".post-navigation-previous[rel=prev][href=?]", post_path(posts(:photography_and_tech)), text: /Previous\s+#{posts(:photography_and_tech).title}/
    assert_select ".post-navigation-next[rel=next][href=?]", post_path(posts(:one))
  end

  test "should render only one post navigation link at each end of the blog" do
    @blog.update!(show_post_navigation: true)

    get post_path(posts(:one))
    assert_select ".post-navigation-previous", count: 1
    assert_select ".post-navigation-next", count: 0

    get post_path(posts(:joel_titleless))
    assert_select ".post-navigation-previous", count: 0
    assert_select ".post-navigation-next", count: 1
  end

  test "should not render post navigation on pages, the home page or the index" do
    @blog.update!(show_post_navigation: true, home_page_id: posts(:about).id)

    get post_path(posts(:contact))
    assert_select ".post-navigation", count: 0

    get blog_home_path(@blog)
    assert_select ".post-navigation", count: 0

    @blog.update!(home_page_id: nil)
    get blog_posts_path
    assert_select ".post-navigation", count: 0
  end

  private

    def structured_data_from_response
      JSON.parse css_select("script[type='application/ld+json']").first.text
    end

    def create_content_with_attachment(blog:, title:, caption:, is_page: false)
      blob = ActiveStorage::Blob.create_and_upload!(
        io: file_fixture("space.jpg").open,
        filename: "space.jpg",
        content_type: "image/jpeg"
      )

      blog.posts.create!(
        title: title,
        content: %(<p>Hello</p><action-text-attachment sgid="#{blob.attachable_sgid}" caption="#{caption}"></action-text-attachment>),
        is_page: is_page,
        status: :published,
        published_at: 30.minutes.ago
      )
    end
end
