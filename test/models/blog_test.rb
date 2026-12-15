require "test_helper"

class BlogTest < ActiveSupport::TestCase
  def setup
    @blog = blogs(:joel)
  end

  test "should reserve subdomain" do
    @blog.subdomain = "pagecord"
    assert_not @blog.valid?
  end

  test "should allow existing reserved subdomain when unchanged" do
    blog = blogs(:pagecord)

    blog.title = "Pagecord"

    assert blog.valid?
  end

  test "should validate format of subdomain" do
    @blog.subdomain = "abcdef-"
    assert_not @blog.valid?

    @blog.subdomain = "%12312"
    assert_not @blog.valid?

    @blog.subdomain = "abcdef_1234"
    assert_not @blog.valid?

    @blog.subdomain = "abcdef1234"
    assert @blog.valid?
  end

  test "should accept a valid avatar" do
    @blog.avatar = { io: file_fixture("avatar.png").open, filename: "avatar.png", content_type: "image/png" }

    assert @blog.valid?
  end

  test "should process the thumb variant of an avatar with a corrupt ICC profile" do
    @blog.avatar = { io: file_fixture("bad-icc-profile.jpg").open, filename: "avatar.jpg", content_type: "image/jpeg" }
    @blog.save!

    assert @blog.avatar.variant(:thumb).processed
  end

  test "should reject an avatar disguised as an image" do
    @blog.avatar = { io: StringIO.new("<svg xmlns='http://www.w3.org/2000/svg'><script>alert(1)</script></svg>"),
                     filename: "avatar.png", content_type: "image/png" }

    assert_not @blog.valid?
    assert_includes @blog.errors[:avatar], "must be a JPEG, PNG or WebP image"
  end

  test "should reject an avatar that is too big" do
    @blog.avatar = { io: file_fixture("avatar.png").open, filename: "avatar.png", content_type: "image/png" }
    @blog.avatar.blob.stubs(:byte_size).returns(Blog::AVATAR_MAX_SIZE + 1)

    assert_not @blog.valid?
    assert_includes @blog.errors[:avatar], "is too big (maximum 5MB)"
  end

  test "should store subdomain in lowercase" do
    @blog.subdomain = "JOEL"
    @blog.save
    assert_equal "joel", @blog.subdomain
  end

  test "should generate unique delivery email" do
    user = User.create!(email: "newuser@newuser.com", blogs_attributes: [ { subdomain: "newuser" } ])
    assert user.blog.delivery_email.present?
    assert user.blog.delivery_email =~ /newuser_[a-zA-Z0-9]{8}@post.pagecord.com/
  end

  test "should not create blogs beyond the user's limit" do
    blog = users(:vivian).blogs.build(subdomain: "vivianextra")

    assert_not blog.valid?
    assert_includes blog.errors[:base], "You can't add another blog because you've already reached your blog limit"
  end

  test "should allow valid custom domain" do
    @blog.custom_domain = "newdomain.com"

    assert @blog.valid?
  end

  test "should not allow invalid custom domain format" do
    @blog.custom_domain = "blah blah"

    assert_not @blog.valid?
  end

  test "should validate restricted custom domain" do
    @blog.custom_domain = "pagecord.com"

    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "Custom domain is restricted"
  end

  test "should record custom domain change" do
    @blog.update!(custom_domain: "newdomain.com")

    assert @blog.valid?
    assert_equal 1, @blog.custom_domain_changes.count
  end

  test "should find a post by url on the subdomain and the custom domain" do
    post = @blog.posts.kept.first
    @blog.update!(custom_domain: "joel.test")

    assert_equal post, @blog.find_post_by_url("https://#{@blog.subdomain}.#{Rails.application.config.x.domain}/#{post.slug}")
    assert_equal post, @blog.find_post_by_url("https://joel.test/posts/#{post.slug}")
  end

  test "should not find a post by url on another host" do
    post = @blog.posts.kept.first

    assert_nil @blog.find_post_by_url("https://elsewhere.example.com/#{post.slug}")
    assert_nil @blog.find_post_by_url("not a url")
    assert_nil @blog.find_post_by_url(nil)
  end

  test "should not record a custom domain change when a nil domain is set to blank" do
    assert_nil @blog.custom_domain

    assert_no_difference -> { @blog.custom_domain_changes.count } do
      @blog.update!(custom_domain: "")
    end
  end

  test "should normalize custom domain" do
    @blog.custom_domain = ""
    @blog.save!

    assert_nil @blog.reload.custom_domain
  end

  test "should take its posts, comments, page views and subscribers with it" do
    @blog.page_views.create!(path: "/", viewed_at: Time.current, visitor_hash: "abc123")
    post_ids = @blog.all_posts.ids
    assert_not_empty post_ids
    assert_not_empty Post::Comment.where(post_id: post_ids)
    assert_not_empty PageView.where(blog: @blog)
    assert_not_empty EmailSubscriber.where(blog: @blog)

    @blog.destroy!

    assert_empty Post.with_discarded.where(id: post_ids)
    assert_empty Post::Comment.where(post_id: post_ids)
    assert_empty PageView.where(blog_id: @blog.id)
    assert_empty EmailSubscriber.where(blog_id: @blog.id)
  end

  test "should validate google site verification" do
    @blog.google_site_verification = "GzmHXW-PA_FXh29Dp31_cgsIx6ZY_h9OgR6r8DZ0I44"
    assert @blog.valid?

    @blog.google_site_verification = "abc123_DEF-456"
    assert @blog.valid?

    @blog.google_site_verification = "simple123"
    assert @blog.valid?

    @blog.google_site_verification = ""
    assert @blog.valid?

    @blog.google_site_verification = nil
    assert @blog.valid?

    @blog.google_site_verification = "invalid code with spaces"
    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "Google site verification can only contain letters, numbers, underscores, and hyphens"
  end

  test "should validate locale" do
    @blog.locale = "en"
    assert @blog.valid?

    @blog.locale = "es"
    assert @blog.valid?

    @blog.locale = "fr"
    assert @blog.valid?

    @blog.locale = "de"
    assert @blog.valid?

    @blog.locale = "fi"
    assert @blog.valid?

    @blog.locale = "invalid"
    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "Locale invalid is not a supported locale"

    @blog.locale = nil
    assert_not @blog.valid?
  end

  test "should have default locale" do
    new_blog = Blog.new(subdomain: "test", user: users(:joel))
    assert_equal "en", new_blog.locale
  end

  test "should sanitize valid custom CSS" do
    @blog.custom_css = ".blog { color: red; }"
    assert @blog.valid?
    assert_equal ".blog { color: red; }", @blog.custom_css
  end

  test "should keep rejected CSS in the attribute so the form can re-render it" do
    nested_css = ".post { color: red; & h1 { color: blue; } }"
    @blog.custom_css = nested_css

    assert_not @blog.valid?
    assert_equal nested_css, @blog.custom_css
  end

  test "should reject custom CSS with XSS attempt via </style>" do
    @blog.custom_css = ".blog { color: red; }</style><script>alert(1)</script>"
    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "</style isn't allowed, because it would end the stylesheet."
  end

  test "should reject custom CSS with </style > whitespace bypass" do
    # HTML5 parsers accept </style > (with whitespace before >) as valid end tag
    @blog.custom_css = '.test:after { content: "</style ><script>alert(1)</script>"; }'
    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "</style isn't allowed, because it would end the stylesheet."
  end

  test "should reject custom CSS with script tags" do
    @blog.custom_css = ".blog { color: red; }<script>alert(1)</script>"
    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "Line 1: there's text that isn't part of a CSS rule."
  end

  test "should reject invalid @import URLs" do
    @blog.custom_css = '@import url("https://evil.com/steal.css");'
    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages.first, "Line 1: @import can only load https URLs"
  end

  test "should allow Google Fonts @import" do
    @blog.custom_css = '@import url("https://fonts.googleapis.com/css2?family=Roboto");'
    assert @blog.valid?
    assert_includes @blog.custom_css, "fonts.googleapis.com"
  end

  test "should allow CSS custom properties" do
    @blog.custom_css = "[data-theme] { --theme-bg: #f4f5dc; --theme-accent: #3a2fad; }"
    assert @blog.valid?
    assert_includes @blog.custom_css, "--theme-bg"
    assert_includes @blog.custom_css, "--theme-accent"
  end

  test "should allow CSS logical properties" do
    @blog.custom_css = "header hr { margin-inline: auto; padding-inline-start: 1rem; }"
    assert @blog.valid?
    assert_includes @blog.custom_css, "margin-inline"
    assert_includes @blog.custom_css, "padding-inline-start"
  end

  test "should allow nth-child with an offset" do
    @blog.custom_css = ".post-card:nth-child(4n+2) { color: red; }"

    assert @blog.valid?, @blog.errors.full_messages.to_sentence
  end

  test "should allow CSS with leading and trailing whitespace" do
    @blog.custom_css = "\n\n.blog { color: red; }\n\n"
    assert @blog.valid?
    assert_includes @blog.custom_css, "color: red"
  end

  test "should reject CSS exceeding size limit" do
    @blog.custom_css = "." + ("a" * 2_500)
    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "Line 1: there's text that isn't part of a CSS rule."
  end

  test "should allow local custom footer links and images" do
    @blog.custom_footer_html = '<hr><a href="/about" target="_blank" rel="noopener noreferrer"><img src="/buttons/made-with-pagecord.gif" alt="Made with Pagecord"></a>'

    assert @blog.valid?
  end

  test "should reject unsafe custom footer HTML" do
    @blog.custom_footer_html = '<img src="https://example.com/x.png" onerror="alert(1)">'

    assert_not @blog.valid?
    assert_match "The onerror attribute on <img> isn't supported.", @blog.errors.full_messages.first
  end

  test "should name the disallowed tag in custom footer HTML" do
    @blog.custom_footer_html = "<p>Hi</p><script>alert(1)</script>"

    assert_not @blog.valid?
    assert_match "The <script> tag isn't supported.", @blog.errors.full_messages.first
  end

  test "should reject a javascript link in custom footer HTML" do
    @blog.custom_footer_html = '<a href="JavaScript:alert(1)">Hi</a>'

    assert_not @blog.valid?
    assert_includes @blog.errors.full_messages, "The href on <a> needs to be an http, https, mailto or relative URL."
  end

  test "should allow classes and aria labels in custom footer HTML" do
    @blog.custom_footer_html = '<div class="links"><a class="badge" href="/about" aria-label="About me">About</a></div>'

    assert @blog.valid?
  end

  test "should accept custom footer HTML the sanitizer only reformats" do
    @blog.custom_footer_html = '<p>Me & you<br/><a href="https://example.com/?a=1&b=2">Link</a></p>'

    assert @blog.valid?
  end

  test "should not touch posts when reply_by_email changes" do
    blog = blogs(:joel)
    post = posts(:one)

    original_post_updated_at = post.updated_at

    travel 1.minute do
      blog.update!(reply_by_email: !blog.reply_by_email)
    end

    assert_equal original_post_updated_at, post.reload.updated_at
  end

  test "should not touch posts when show_upvotes changes" do
    blog = blogs(:joel)
    post = posts(:one)

    original_updated_at = post.updated_at

    travel 1.minute do
      blog.update!(show_upvotes: !blog.show_upvotes)
    end

    assert_equal original_updated_at, post.reload.updated_at
  end

  # Moderation is an ongoing service, so the stored preference only holds while
  # the plan pays for it.
  test "accepts_comments? follows premium access" do
    assert @blog.accepts_comments?

    @blog.user.subscription.destroy
    @blog.user.update!(created_at: 30.days.ago)

    assert_not @blog.reload.accepts_comments?
  end

  # Otherwise the moderation queue nags about work that can't be done: approving
  # publishes nothing and the row links to a post in the trash.
  test "comments exclude those on trashed posts" do
    blog = blogs(:joel)
    post = posts(:one)

    assert_difference -> { blog.comments.pending.count }, -1 do
      post.discard!
      blog.reload
    end

    assert_difference -> { blog.comments.pending.count }, 1 do
      post.undiscard!
      blog.reload
    end
  end

  test "should purge cloudflare cache on update" do
    blog = blogs(:joel)

    Rails.stubs(:env).returns(ActiveSupport::EnvironmentInquirer.new("production"))

    job = mock
    job.expects(:perform_later).with(blog.id, nil).once
    PurgeCloudflareCacheJob.expects(:set).with(wait: 5.seconds).returns(job)

    blog.update!(title: "New Title")
  end

  test "should purge cloudflare cache when the cache server doesn't answer" do
    blog = blogs(:joel)

    Rails.stubs(:env).returns(ActiveSupport::EnvironmentInquirer.new("production"))
    Rails.cache.stubs(:write).returns(false)
    Rails.cache.stubs(:exist?).returns(false)

    job = mock
    job.expects(:perform_later).with(blog.id, nil).once
    PurgeCloudflareCacheJob.expects(:set).with(wait: 5.seconds).returns(job)

    blog.update!(title: "New Title")
  end

  test "should not purge cloudflare cache again while a purge is already claimed" do
    blog = blogs(:joel)

    Rails.stubs(:env).returns(ActiveSupport::EnvironmentInquirer.new("production"))
    Rails.cache.stubs(:write).returns(false)
    Rails.cache.stubs(:exist?).returns(true)
    PurgeCloudflareCacheJob.expects(:set).never

    blog.update!(title: "New Title")
  end

  test "a renamed blog purges the cache under its old subdomain too" do
    blog = blogs(:joel)

    Rails.stubs(:env).returns(ActiveSupport::EnvironmentInquirer.new("production"))

    job = mock
    job.expects(:perform_later).with(blog.id, "joel").once
    PurgeCloudflareCacheJob.expects(:set).with(wait: 5.seconds).returns(job)

    blog.update!(subdomain: "joelrenamed")
  end

  test "a bio cannot contain attachments, whatever the plan" do
    blog = blogs(:vivian)
    blog.bio = image_attachment_html(1)

    assert_not blog.valid?
    assert_equal "can't contain attachments", blog.errors[:bio].first

    subscriber = blogs(:joel)
    subscriber.bio = image_attachment_html(1)

    assert_not subscriber.valid?
  end


  test "branding reappears when a subscription lapses" do
    blog = blogs(:joel)
    blog.update!(show_branding: false)

    assert_not blog.branding_visible?

    blog.user.subscription.update!(next_billed_at: 1.day.ago)

    assert blog.reload.branding_visible?
  end

  test "branding shows for a free blog" do
    assert blogs(:vivian).branding_visible?
  end

  test "replies stop when premium access lapses" do
    blog = blogs(:joel)
    blog.update!(reply_by_email: true)

    assert blog.accepts_replies?

    blog.user.subscription.update!(next_billed_at: 1.day.ago)

    assert_not blog.reload.accepts_replies?
  end

  test "replies are included in the trial" do
    blog = blogs(:vivian)
    blog.update!(reply_by_email: true)
    blog.user.update!(trial_ends_at: 7.days.from_now)

    assert blog.user.on_trial?
    assert blog.accepts_replies?
  end

  test "date format follows the language until a preset is chosen" do
    blog = blogs(:joel)
    blog.update!(locale: "de")

    assert_equal "%d.%m.%Y", blog.post_date_format
    assert_equal "%d/%m", blog.month_day_format

    blog.update!(date_format: "yyyy-mm-dd")

    assert_equal "%Y-%m-%d", blog.post_date_format
    assert_equal "%m-%d", blog.month_day_format
  end

  test "date format must be a preset" do
    blog = blogs(:joel)

    blog.date_format = "%Y"
    assert_not blog.valid?

    blog.date_format = ""
    assert blog.valid?
    assert_nil blog.date_format
  end

  test "a title is at most 100 characters" do
    blog = blogs(:joel)
    blog.title = "a" * 101

    assert_not blog.valid?
  end
end
