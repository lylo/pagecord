require "test_helper"

class PostTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "should generate a token on create" do
    post = Post.create(blog: blogs(:joel), title: "a new post", content: "content")
    assert post.token.present?
  end

  test "should not be valid without body or title" do
    @post = Post.new(blog: blogs(:joel), content: nil, title: nil)
    assert_not @post.valid?
  end

  test "link_url must be an http or https address" do
    post = posts(:one)

    post.link_url = " https://example.com/article "
    assert post.valid?
    assert_equal "https://example.com/article", post.link_url

    post.link_url = ""
    assert_nil post.link_url

    post.link_url = "https://de.wikipedia.org/wiki/Müller?q=a|b"
    assert post.valid?

    post.link_url = "javascript:alert(1)"
    assert_not post.valid?
  end

  test "a link post needs a title" do
    post = posts(:joel_titleless)
    post.link_url = "https://example.com/article"

    assert_not post.valid?
    assert_equal [ "needs a post title" ], post.errors[:link_url]
  end

  test "a page can't be a link post" do
    page = posts(:draft_page)
    page.link_url = "https://example.com/article"

    assert_not page.valid?
    assert_equal [ "Link URL can only be set on posts" ], page.errors.full_messages_for(:link_url)
  end

  test "published at should be set on create for published posts" do
    post = blogs(:joel).posts.create! title: "my new post", content: "this is my new post", status: :published

    assert post.published_at.present?
  end

  test "published at should not be set on create for draft posts" do
    post = blogs(:joel).posts.create! title: "my new post", content: "this is my new post", status: :draft

    assert post.published_at.nil?
  end

  test "visible scope shows only published, released, unhidden posts" do
    future = Post.create(blog: blogs(:joel), title: "later", published_at: 1.day.from_now)
    draft = Post.create(blog: blogs(:joel), title: "draft", content: "content", status: :draft)

    assert_not Post.visible.include?(future)
    assert_not Post.visible.include?(draft)
    assert_not Post.published.include?(draft)
    assert Post.draft.include?(draft)
  end

  test "should scope pages correctly" do
    blog = blogs(:joel)
    page = blog.posts.create!(title: "Test About Page", content: "About content", is_page: true, status: :published)
    post = blog.posts.create!(title: "Test Post", content: "Post content", is_page: false, status: :published)

    assert_includes blog.pages, page
    assert_not_includes blog.pages, post
    assert_includes blog.posts, post
    assert_not_includes blog.posts, page
  end

  test "should honor manual published_at when updating a published post" do
    post = posts(:one)
    manual_date = 1.year.ago.beginning_of_day
    post.update!(published_at: manual_date)
    assert_equal manual_date, post.published_at
  end

  test "should clamp a future published_at for the home page" do
    blog = blogs(:joel)
    page = blog.pages.create!(title: "Home", content: "welcome", is_home_page: true)
    blog.update!(home_page: page)

    page.update!(published_at: 1.week.from_now)

    assert_not page.scheduled?
    assert page.published_at <= Time.current
  end

  test "should not clamp a future published_at for a normal post" do
    published_at = 1.week.from_now
    post = blogs(:joel).posts.create!(title: "scheduled", content: "later", published_at:)

    assert_equal published_at.to_time.to_i, post.published_at.to_time.to_i
  end

  test "scheduling a post queues its release for the publish time" do
    published_at = 1.week.from_now.change(usec: 0)

    assert_enqueued_with(job: Post::ReleaseJob, at: published_at) do
      blogs(:joel).posts.create!(title: "scheduled", content: "later", published_at:)
    end
  end

  test "rescheduling a post queues its release for the new time" do
    post = blogs(:joel).posts.create!(title: "scheduled", content: "later", published_at: 1.week.from_now)
    published_at = 2.weeks.from_now.change(usec: 0)

    assert_enqueued_with(job: Post::ReleaseJob, at: published_at) do
      post.update!(published_at:)
    end
  end

  test "editing a scheduled post queues no further release" do
    post = blogs(:joel).posts.create!(title: "scheduled", content: "later", published_at: 1.week.from_now)

    assert_no_enqueued_jobs(only: Post::ReleaseJob) do
      post.update!(title: "still scheduled")
    end
  end

  test "releasing a post that has gone live touches its blog" do
    post = blogs(:joel).posts.create!(title: "scheduled", content: "later", published_at: 1.hour.from_now)

    travel 2.hours do
      assert_changes -> { post.blog.reload.updated_at } do
        post.release
      end
    end
  end

  test "releasing a post that is still scheduled or back in draft leaves its blog alone" do
    scheduled = blogs(:joel).posts.create!(title: "scheduled", content: "later", published_at: 1.day.from_now)
    draft = blogs(:joel).posts.create!(title: "draft", content: "later", status: :draft, published_at: 1.hour.from_now)

    travel 2.hours do
      assert_no_changes -> { blogs(:joel).reload.updated_at } do
        scheduled.release
        draft.release
      end
    end
  end

  test "a post published now or left as a draft queues no release" do
    assert_no_enqueued_jobs(only: Post::ReleaseJob) do
      blogs(:joel).posts.create!(title: "now", content: "now")
      blogs(:joel).posts.create!(title: "draft", content: "later", status: :draft, published_at: 1.week.from_now)
    end
  end

  test "summary should return truncated text content" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      title: "Test Post",
      content: "This is a long post with lots of text content that should be truncated when we call the summary method with a limit."
    )

    summary = post.summary(limit: 50)
    assert_equal "This is a long post with lots of text content...", summary
  end

  test "summary should return empty string when no text content" do
    blog = blogs(:joel)
    post = blog.posts.new(
      title: "Image Only Post",
      content: "<figure><img src='test.jpg'><figcaption>Test Image</figcaption></figure>"
    )

    summary = post.summary
    assert_equal "", summary
  end

  test "card_excerpt_html is the whole teaser when there is an excerpt break" do
    post = blogs(:joel).posts.create!(
      content: "<p>Intro text for cards.</p><p>{{ more }}</p><p>Body text should stay off cards.</p>"
    )

    assert_equal "<p>Intro text for cards.</p>", post.card_excerpt_html
  end

  test "card_excerpt_html shortens the post when there is no excerpt break" do
    post = blogs(:joel).posts.create!(content: "<p>#{"word " * 100}</p>")

    assert_operator post.card_excerpt_html.length, :<, 340
  end

  test "should not rebuild text_summary when content has not changed" do
    post = blogs(:joel).posts.create!(title: "Guarded", content: "Original content.")
    post.stubs(:plain_text_content).raises("text summary should not be rebuilt")

    post.update!(title: "Renamed")

    assert_equal "Original content.", post.text_summary
  end

  test "text summary ignores video attachment filenames" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("video"),
      filename: "clip.mov",
      content_type: "video/quicktime"
    )
    post = blogs(:joel).posts.create!(
      content: %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>)
    )

    assert_equal "", post.text_summary
  end

  test "saving a post does not render its attachments" do
    ActionText::Content.any_instance.expects(:render_attachments).never

    blogs(:vivian).posts.create!(content: image_attachment_html(2), status: :published)
  end

  test "a save that crosses the allowance is allowed, the next one is not" do
    blog = blogs(:vivian)
    fill_upload_quota(blog.user, UploadQuota::FREE_LIMIT - 1)

    assert blog.posts.create!(content: image_attachment_html(3), status: :published).persisted?
    assert blog.user.upload_quota.exceeded?
    assert_not blog.posts.build(content: image_attachment_html(1), status: :published).valid?
  end

  test "a trial user is capped like a free user" do
    blog = blogs(:vivian)
    blog.user.update!(trial_ends_at: 7.days.from_now)
    fill_upload_quota(blog.user, UploadQuota::FREE_LIMIT)

    post = blog.posts.build(content: image_attachment_html(1), status: :published)

    assert_not post.valid?
    assert_match(/free uploads/, post.errors[:content].first)
  end

  test "an over quota user can still save a post without adding images" do
    blog = blogs(:vivian)
    post = blog.posts.create!(content: image_attachment_html(2), status: :published)
    fill_upload_quota(blog.user, UploadQuota::FREE_LIMIT - 2)

    assert blog.user.upload_quota.exceeded?
    assert post.update(title: "Renamed")
  end

  test "an over quota user can remove an image and save" do
    blog = blogs(:vivian)
    post = blog.posts.create!(content: image_attachment_html(2), status: :published)
    fill_upload_quota(blog.user, UploadQuota::FREE_LIMIT - 2)

    assert post.update(content: "<p>No pictures any more</p>")
  end

  test "a free user cannot attach video" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("video"), filename: "clip.mp4", content_type: "video/mp4")
    post = blogs(:vivian).posts.build(content: attachment_node_for(blob), status: :published)

    assert_not post.valid?
    assert_equal "Video uploads need a paid subscription", post.errors[:content].first
  end

  test "a forged sgid does not count against the allowance" do
    blog = blogs(:vivian)
    fill_upload_quota(blog.user, UploadQuota::FREE_LIMIT)

    post = blog.posts.build(content: %(<p>Hi</p><action-text-attachment sgid="not-a-real-sgid"></action-text-attachment>), status: :published)

    assert post.valid?
  end

  test "validating the allowance does not resolve one blob per embed" do
    blog = blogs(:vivian)
    content = image_attachment_html(10)

    query_count = 0
    counter = ->(name, started, finished, unique_id, payload) {
      query_count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached]
    }

    post = blog.posts.build(content: content, status: :published)
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { post.save! }

    assert_operator query_count, :<, 40, "Expected bounded query count, got #{query_count}"
  end

  test "rendering content loads its embedded blobs in one query" do
    post = blogs(:vivian).posts.create!(content: image_attachment_html(2), status: :published)
    post = Post.find(post.id)

    assert_queries_match(/FROM "active_storage_blobs"/, count: 1) do
      assert_equal 2, Nokogiri::HTML5.fragment(post.content.to_s).css("figure img").size
    end
  end

  test "content with a deleted blob still renders the others" do
    post = blogs(:vivian).posts.create!(content: image_attachment_html(2), status: :published)
    post.rich_text_content.embeds.first.purge

    assert_equal 1, Nokogiri::HTML5.fragment(Post.find(post.id).content.to_s).css("figure img").size
  end

  test "first_media returns first image or video attachment" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("video"),
      filename: "clip.mov",
      content_type: "video/quicktime"
    )
    post = blogs(:joel).posts.create!(
      content: %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>)
    )

    rendered_post = Post.where(id: post.id).for_blog_render.first

    assert_equal blob, rendered_post.first_media
  end

  test "first_image_alt reads alt from the first image's attachment" do
    post = Post.new(content: <<~HTML)
      <action-text-attachment sgid="harbour" alt="A harbour at dawn"></action-text-attachment>
      <action-text-attachment sgid="lighthouse" alt="A lighthouse"></action-text-attachment>
    HTML
    post.stubs(:first_image).returns(stub(attachable_sgid: "lighthouse"))

    assert_equal "A lighthouse", post.first_image_alt
  end

  test "content_media_attachments follows document order" do
    a, b, c = 3.times.map { |i|
      ActiveStorage::Blob.create_and_upload!(io: StringIO.new("img#{i}"), filename: "#{i}.jpg", content_type: "image/jpeg")
    }
    tag = ->(blob) { %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>) }

    post = blogs(:joel).posts.create!(content: [ a, b, c ].map(&tag).join)
    post.update!(content: [ c, a, b ].map(&tag).join)

    assert_equal [ c, a, b ], Post.where(id: post.id).for_blog_render.first.content_media_attachments
  end

  test "has_text_content? should return false for URL-only posts" do
    blog = blogs(:joel)
    post = blog.posts.new(
      title: "URL Only Post",
      content: "https://example.com"
    )

    assert_not post.has_text_content?
  end

  test "should exclude hidden posts from visible scope" do
    post = Post.create(blog: blogs(:joel), title: "hidden post", content: "content", hidden: true)
    assert_not Post.visible.include?(post)
  end

  test "should include non-hidden posts in visible scope" do
    post = Post.create(blog: blogs(:joel), title: "public post", content: "content", hidden: false)
    assert Post.visible.include?(post)
  end

  test "pages require a title" do
    blog = blogs(:joel)
    page = blog.posts.new(content: "Page content", is_page: true, title: "")
    assert_not page.valid?
    assert_includes page.errors[:title], "can't be blank"
  end

  test "should set text_summary even when post has a title" do
    blog = blogs(:joel)
    post = blog.posts.create!(title: "My Title", content: "This content should be cached.")

    assert_equal "This content should be cached.", post.text_summary
  end

  test "should reject content over the size limit rather than truncating it" do
    post = blogs(:joel).posts.build(content: "<p>#{"a" * Post::MAX_CONTENT_SIZE}</p>")

    assert_not post.valid?
    assert_includes post.errors[:content], "is too long (maximum 256 KB)"
  end

  test "should leave an oversized legacy post editable when its content is untouched" do
    post = blogs(:joel).posts.create!(title: "Legacy", content: "small")
    post.rich_text_content.update_column(:body, "<p>#{"a" * Post::MAX_CONTENT_SIZE}</p>")

    assert post.reload.update(title: "Renamed")
  end

  test "text_summary strips WordPress-style excerpt marker" do
    blog = blogs(:joel)
    post = blog.posts.create!(content: "<p>Before</p><!--more--><p>After</p>")

    assert_equal "Before After", post.text_summary
  end

  test "text_summary drops footnote markers" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: %(<p>Some text<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup>.</p>\n<ol data-footnotes><li id="fn-1"><p>The note.</p></li></ol>)
    )

    assert_equal "Some text. The note.", post.text_summary
  end

  test "excerpt_html returns teaser HTML while text_summary keeps full content" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<p>Intro text.</p><p>{{ more }}</p><p>Body text stays in the full summary.</p>"
    )

    assert_equal "<p>Intro text.</p>", post.excerpt_html
    assert_equal "Intro text. Body text stays in the full summary.", post.text_summary
  end

  test "should update text_summary when content changes on untitled post" do
    blog = blogs(:joel)
    post = blog.posts.create!(content: "Original content")

    assert_equal "Original content", post.text_summary

    post.update!(content: "Updated content")
    post.reload

    assert_equal "Updated content", post.text_summary
  end

  test "display_title should use title when present" do
    blog = blogs(:joel)
    post = blog.posts.create!(title: "My Title", content: "Content")

    assert_equal "My Title", post.display_title
  end

  test "display_title should use text_summary when title is blank" do
    blog = blogs(:joel)
    post = blog.posts.create!(content: "This is my content that will be used as the title")

    assert_equal "This is my content that will be used as the title", post.display_title
  end

  test "display_title should still use full text_summary when excerpt break is present" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<p>Intro title text.</p><p>{{ more }}</p><p>Body text stays part of the title fallback.</p>"
    )

    assert_equal "Intro title text. Body text stays part of the title fallback.", post.display_title
  end

  test "display_title should truncate long text_summary" do
    blog = blogs(:joel)
    long_content = "This is a very long piece of content " * 10
    post = blog.posts.create!(content: long_content)

    assert_operator post.display_title.length, :<=, 64
    assert post.display_title.end_with?("...")
  end

  test "display_title should return Untitled when no title or text_summary" do
    blog = blogs(:joel)
    post = blog.posts.new(content: "<figure><img src='test.jpg'></figure>")

    assert_equal "Untitled", post.display_title
  end

  test "display_title should use a sole image's caption, then its alt text" do
    blog = blogs(:joel)
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")
    image = ->(attributes) { ActionText::Attachment.from_attachable(blob, **attributes).to_html }

    assert_equal "Harbour at dusk", blog.posts.new(content: image.(caption: "Harbour at dusk", alt: "Boats")).display_title
    assert_equal "Boats", blog.posts.new(content: image.(alt: "Boats")).display_title
    assert_equal "Untitled", blog.posts.new(content: image.(alt: "Boats") + image.(alt: "Sea")).display_title
  end

  test "display_title should not include tags" do
    blog = blogs(:joel)
    post = blog.posts.create!(content: "<p>This is a test</p><p>{{ posts limit:5 }}</p>")

    assert_equal "This is a test", post.display_title
  end

  test "text_summary should preserve space between paragraphs" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<p>First paragraph ends here.</p><p>Second paragraph starts here.</p>"
    )

    # Should have space between sentences from different paragraphs
    assert_equal "First paragraph ends here. Second paragraph starts here.", post.text_summary
    assert_includes post.text_summary, "here. Second"
  end

  test "text_summary should preserve space between headings and paragraphs" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<h1>My Heading</h1><p>Paragraph text here.</p>"
    )

    assert_equal "My Heading Paragraph text here.", post.text_summary
    assert_includes post.text_summary, "Heading Paragraph"
  end

  test "text_summary should preserve space between list items" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<ul><li>First item.</li><li>Second item.</li></ul>"
    )

    assert_equal "First item. Second item.", post.text_summary
    assert_includes post.text_summary, "item. Second"
  end

  test "text_summary should preserve space between divs" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<div>First block.</div><div>Second block.</div>"
    )

    assert_equal "First block. Second block.", post.text_summary
    assert_includes post.text_summary, "block. Second"
  end

  test "text_summary should preserve space between line breaks" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<p>First paragraph ends here.<br><br>Second paragraph starts here.</p>"
    )

    assert_equal "First paragraph ends here. Second paragraph starts here.", post.text_summary
    assert_includes post.summary(limit: 324), "here. Second"
  end

  test "text_summary should preserve space between table cells" do
    blog = blogs(:joel)
    post = blog.posts.create!(
      content: "<table><tr><td>First cell.</td><td>Second cell.</td></tr></table>"
    )

    assert_equal "First cell. Second cell.", post.text_summary
    assert_includes post.text_summary, "cell. Second"
  end

  test "locale should accept valid locales" do
    blog = blogs(:joel)
    Localisable::SUPPORTED_LOCALES.each do |locale|
      post = blog.posts.build(content: "Test post", locale: locale)
      assert post.valid?, "Expected locale '#{locale}' to be valid"
    end
  end

  test "locale should normalize blank string to nil" do
    blog = blogs(:joel)
    post = blog.posts.create!(content: "Test post", locale: "")

    assert_nil post.locale
  end

  test "locale should reject invalid locales" do
    blog = blogs(:joel)
    post = blog.posts.build(content: "Test post", locale: "invalid")
    assert_not post.valid?
    assert_includes post.errors[:locale], "invalid is not a supported locale"
  end

  test "effective_locale should return post locale when set" do
    blog = blogs(:joel)
    post = blog.posts.create!(content: "Test post", locale: "es")

    assert_equal "es", post.effective_locale
  end

  test "effective_locale should return blog locale when post locale is nil" do
    blog = blogs(:joel)
    blog.update!(locale: "fr")
    post = blog.posts.create!(content: "Test post")

    assert_nil post.locale
    assert_equal "fr", post.effective_locale
  end

  # touch_blog callback tests

  test "should touch blog when published post is created" do
    blog = blogs(:joel)
    original_updated_at = blog.updated_at

    travel 1.minute do
      blog.posts.create!(content: "New post", status: :published)
    end

    assert_not_equal original_updated_at, blog.reload.updated_at
  end

  test "should touch blog when published post is updated" do
    blog = blogs(:joel)
    post = posts(:one)
    original_updated_at = blog.updated_at

    travel 1.minute do
      post.update!(title: "Updated title")
    end

    assert_not_equal original_updated_at, blog.reload.updated_at
  end

  test "should touch blog when published post is destroyed" do
    blog = blogs(:joel)
    post = posts(:one)
    original_updated_at = blog.updated_at

    travel 1.minute do
      post.destroy!
    end

    assert_not_equal original_updated_at, blog.reload.updated_at
  end

  test "should not touch the blog for every post when the blog is destroyed" do
    blog = blogs(:joel)
    Blog.any_instance.expects(:touch).never

    blog.destroy!
  end

  test "should purge attachment blobs when a post is destroyed" do
    post = blogs(:joel).posts.create!(content: "With a file", status: :published)
    post.attachments.attach(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")

    assert_difference -> { ActiveStorage::Blob.count }, -1 do
      perform_enqueued_jobs { post.destroy! }
    end
  end

  test "should touch blog when post status changes to published" do
    blog = blogs(:joel)
    post = blog.posts.create!(content: "Draft post", status: :draft)
    original_updated_at = blog.reload.updated_at

    travel 1.minute do
      post.update!(status: :published)
    end

    assert_not_equal original_updated_at, blog.reload.updated_at
  end

  test "plain_text_from strips attachment markers, urls, and dynamic variables" do
    html = %(<h1>Trip</h1><p>Photos [beach.jpg] from https://example.com {{author}}</p>)
    assert_equal "Trip Photos from", Post.new(blog: blogs(:joel)).send(:plain_text_from, html)
  end

  test "plain_text_from drops figcaptions and treats breaks and blocks as spaces" do
    html = %(<figure><img><figcaption>caption</figcaption></figure><p>One</p><p>Two<br>Three</p>)
    assert_equal "One Two Three", Post.new(blog: blogs(:joel)).send(:plain_text_from, html)
  end

  test "plain_text_content returns the text and ignores attachment tags" do
    post = blogs(:joel).posts.build(content: "<p>Caption</p>#{attachment_tag("gid://unresolved")}")
    assert_equal "Caption", post.plain_text_content
  end

  test "content_present accepts text or attachments and rejects empty content" do
    assert blogs(:joel).posts.build(content: "Just words").valid?
    assert blogs(:joel).posts.build(content: attachment_tag("gid://unresolved")).valid?

    empty = blogs(:joel).posts.build(content: "<div></div>")
    assert_not empty.valid?
    assert_includes empty.errors[:content], "can't be blank"
  end

  # These run on every post save, so they must check presence and extract text
  # from the parsed HTML without resolving the embeds - one blob query each is
  # an N+1 on image-heavy posts. Keep the sgid real: a fake one never resolves,
  # so assert_no_queries would pass without guarding anything.
  test "content_present and plain_text_content never resolve attachment sgids" do
    blob = ActiveStorage::Blob.create_before_direct_upload!(
      filename: "photo.jpg", byte_size: 1, checksum: "x", content_type: "image/jpeg"
    )
    post = blogs(:joel).posts.build(content: attachment_tag(blob.attachable_sgid) * 3)

    assert_no_queries do
      post.content_present
      post.plain_text_content
    end
  end

  test "a free user can attach audio" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("audio"), filename: "track.mp3", content_type: "audio/mpeg")

    assert blogs(:vivian).posts.build(content: attachment_node_for(blob), status: :published).valid?
  end

  test "has audio only when an audio file is attached to the body" do
    audio = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("audio"), filename: "track.mp3", content_type: "audio/mpeg")
    image = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")

    assert blogs(:joel).posts.build(content: attachment_node_for(audio)).has_audio?
    assert_not blogs(:joel).posts.build(content: attachment_node_for(image)).has_audio?
    assert_not blogs(:joel).posts.build(content: "<p>Just words</p>").has_audio?
  end

  test "a lapsed subscriber can still edit a post containing their video" do
    blog = blogs(:joel)
    video = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("video"), filename: "clip.mp4", content_type: "video/mp4")
    post = blog.posts.create!(title: "Has video", content: attachment_node_for(video), status: :published)
    blog.user.subscription.update!(next_billed_at: 1.day.ago)

    assert post.reload.update(title: "Renamed")
  end

  test "a lapsed subscriber cannot add a new video" do
    blog = blogs(:joel)
    blog.user.subscription.update!(next_billed_at: 1.day.ago)
    video = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("video"), filename: "clip.mp4", content_type: "video/mp4")

    post = blog.posts.build(content: attachment_node_for(video), status: :published)

    assert_not post.valid?
    assert_equal "Video uploads need a paid subscription", post.errors[:content].first
  end

  test "previous and next posts are the visible neighbours by published_at" do
    post = posts(:two)

    assert_equal posts(:photography_and_tech), post.previous_post
    assert_equal posts(:one), post.next_post
  end

  test "previous and next posts skip hidden, draft and scheduled posts and pages" do
    assert_nil posts(:one).next_post
    assert_equal posts(:joel_spanish), posts(:joel_titleless).next_post
    assert_nil posts(:joel_titleless).previous_post

    posts(:one).update_columns(published_at: 1.day.from_now)
    assert_nil posts(:two).next_post
  end

  test "previous and next posts break published_at ties on id" do
    older, newer = posts(:photography_and_tech), posts(:two)
    older.update_columns(published_at: newer.published_at)

    assert_includes [ newer.previous_post, newer.next_post ], older
    assert_includes [ older.previous_post, older.next_post ], newer
  end

  private

    def attachment_tag(sgid)
      %(<action-text-attachment sgid="#{sgid}" content-type="image/jpeg"></action-text-attachment>)
    end
end
