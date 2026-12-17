require "test_helper"

class App::PostsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:vivian)
    login_as @user
  end

  test "should serve the static 406 page to an unsupported browser" do
    get app_posts_url, headers: { "User-Agent" => "Mozilla/5.0 (Linux; Android 9; Nexus 5 Build/MRA58N) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/80.0.3987.149 Mobile Safari/537.36" }

    assert_response :not_acceptable
    assert_select "h1", text: "Your browser isn't supported"
  end

  test "a scheduled post is marked in the published list" do
    @user.blog.posts.create!(title: "Next week", content: "later", published_at: 1.week.from_now)

    get app_posts_url

    assert_select "span[title^='Publishes on']", text: "Scheduled", count: 1
    assert_select "a[title='Preview scheduled post']", count: 1
  end

  test "an empty blog gets the first steps note until it has a post or page" do
    @user.blog.all_posts.update_all(discarded_at: Time.current)

    get app_posts_url
    assert_select ".post-it a", text: "Write your first post"

    @user.blog.all_posts.first.update_column(:discarded_at, nil)
    get app_pages_url
    assert_select ".post-it", 0
  end

  test "show is a read-only page for a published post, with a way to edit it" do
    post = posts(:three)

    get app_post_url(post)

    assert_response :success
    assert_select "h1", text: post.title
    assert_select "a[href='#{edit_app_post_path(post)}'][data-hotkey='e']"
    assert_select "lexxy-editor", count: 0
  end

  test "show gives an untitled post no heading" do
    post = @user.blog.posts.create!(content: "Just a note")

    get app_post_url(post)

    assert_select "h1", count: 0
    assert_select ".lexxy-content", text: /Just a note/
  end

  test "show sends a draft to the editor" do
    get app_post_url(posts(:vivian_draft))

    assert_redirected_to edit_app_post_url(posts(:vivian_draft))
  end

  test "edit shows the settings panel" do
    get edit_app_post_url(@user.blog.posts.published.first)

    assert_select "[data-controller~=settings-panel]"
    assert_select "h2", text: "Post settings"
  end

  test "edit offers to email a sendable post" do
    login_as users(:joel)
    blogs(:joel).update!(email_subscriptions_enabled: true, email_delivery_mode: :individual)

    get edit_app_post_url(posts(:photography_and_tech))

    assert_select ".sheet-top-band", text: /Send this post to your/
  end

  test "edit offers to email a hidden post while saying it stays hidden" do
    login_as users(:joel)
    blogs(:joel).update!(email_subscriptions_enabled: true, email_delivery_mode: :individual)
    posts(:photography_and_tech).update!(hidden: true)

    get edit_app_post_url(posts(:photography_and_tech))

    assert_select ".sheet-top-band", text: /hidden on your blog, but you can still send it/
    assert_select "form[action=?]", app_post_broadcast_path(posts(:photography_and_tech))
  end

  test "edit says when the next send is allowed once the monthly allowance is used" do
    login_as users(:joel)
    users(:joel).update!(admin: false)
    blogs(:joel).update!(email_subscriptions_enabled: true, email_delivery_mode: :individual)
    User.any_instance.stubs(:emails_sent_this_month).returns(User::NewsletterSending::MONTHLY_EMAIL_ALLOWANCE)

    get edit_app_post_url(posts(:photography_and_tech))

    assert_select ".sheet-top-band", text: /Monthly email limit reached.*1 #{Date.current.next_month.strftime("%B")}/
    assert_select "form[action=?]", app_post_broadcast_path(posts(:photography_and_tech)), count: 0
  end

  test "edit says an older post can no longer be emailed" do
    login_as users(:joel)
    blogs(:joel).update!(email_subscriptions_enabled: true, email_delivery_mode: :individual)
    posts(:photography_and_tech).update!(published_at: 15.days.ago)

    get edit_app_post_url(posts(:photography_and_tech))

    assert_select ".sheet-top-band", text: /within 14 days of their publish date/
    assert_select "form[action=?]", app_post_broadcast_path(posts(:photography_and_tech)), count: 0
  end

  test "edit says when a post was included in a weekly digest" do
    login_as users(:joel)
    blogs(:joel).update!(email_subscriptions_enabled: true, email_delivery_mode: :individual)
    digest = PostDigest.create!(blog: blogs(:joel), kind: :weekly_digest)
    digest.digest_posts.create!(post: posts(:photography_and_tech))

    get edit_app_post_url(posts(:photography_and_tech))

    assert_select ".sheet-top-band", text: /Included in the weekly digest on/
    assert_select "form[action=?]", app_post_broadcast_path(posts(:photography_and_tech)), count: 0
  end

  test "edit shows when a post was emailed" do
    login_as users(:joel)
    blogs(:joel).update!(email_subscriptions_enabled: true, email_delivery_mode: :individual)
    digest = PostDigest.create!(blog: blogs(:joel), kind: :individual, delivered_at: Time.current)
    digest.digest_posts.create!(post: posts(:photography_and_tech))

    get edit_app_post_url(posts(:photography_and_tech))

    assert_select ".sheet-top-band", text: /Emailed to/
  end

  test "should get new post page" do
    get new_app_post_url

    assert_response :success
    assert_select "form#post-form" do
      assert_select "button[type=submit]", text: /Publish Post/
      assert_select "button[type=submit]" do |elements|
        assert_match "Save Draft", elements.first.text
      end
    end
    assert_select "button[aria-label='Page ideas and help']", false
  end

  test "should get root" do
    get app_root_url
    assert_response :success
  end

  # The footer sits inside the posts turbo frame so pagination swaps with the
  # results, but the trash page has no such frame to render into.
  test "the trash link leaves the posts frame" do
    @user.blog.posts.create!(title: "Gone", content: "Body").discard

    get app_posts_path

    assert_select "a[href=?][data-turbo-frame=_top]", app_posts_trash_path
  end

  test "should get posts index" do
    get app_posts_url

    assert_response :success
    assert_select "a.btn-group-item", text: /Published/
    assert_select "a.btn-group-item", text: /Drafts/

    get app_posts_url(tab: "drafts")

    assert_response :success
    assert_select "div#draft_posts"
  end

  test "heading shows blog switcher" do
    get app_posts_url

    assert_response :success
    assert_select "[data-controller='toggle']"
    assert_select "[data-toggle-target='element']"
    assert_select "a[href='#{app_blogs_path}']", text: "Manage blogs"
    assert_select "turbo-frame#heading_blog_title", false
  end

  test "should publish post" do
    assert_difference("@user.blog.posts.count") do
      post app_posts_url, params: {
        context_blog_id: @user.blog.id,
        post: { title: "New Post", content: "New content" }
      }
    end

    assert_redirected_to app_post_url(Post.last)
    assert @user.blog.posts.last.published?
    assert_equal "New Post", @user.blog.posts.last.title
    assert_equal "New content", @user.blog.posts.last.content.to_s.strip
  end

  test "should not create post for unverified user" do
    @user.update!(verified: false)

    assert_no_difference("@user.blog.posts.count") do
      post app_posts_url, params: {
        context_blog_id: @user.blog.id,
        post: { title: "New Post", content: "New content" }
      }
    end

    assert_redirected_to login_path
    assert_nil session[:user_id]
  end

  test "should create hidden post" do
    assert_difference("@user.blog.posts.count") do
      post app_posts_url, params: {
        context_blog_id: @user.blog.id,
        post: { title: "Hidden Post", content: "Hidden content", hidden: true }
      }
    end

    assert_redirected_to app_post_url(Post.last)
    created_post = @user.blog.posts.last
    assert created_post.published?
    assert created_post.hidden?
    assert_equal "Hidden Post", created_post.title
  end

  test "should save draft post" do
    assert_difference("@user.blog.posts.count") do
      post app_posts_url, params: {
        context_blog_id: @user.blog.id,
        post: { title: "New Post", content: "New content", status: "draft" }
      }
    end

    assert_redirected_to app_posts_url(tab: "drafts")
    assert @user.blog.posts.last.draft?
  end

  test "should permanently delete post" do
    post_to_destroy = @user.blog.posts.first
    post_to_destroy.discard!

    assert_difference("@user.blog.posts.count", -1) do
      delete app_post_url(post_to_destroy)
    end
    assert_redirected_to app_posts_trash_path
  end

  test "should re-render new form when save fails with open_graph_image attached" do
    user = users(:joel)
    login_as user
    image = fixture_file_upload("avatar.png", "image/png")

    Post.any_instance.stubs(:save).returns(false)

    post app_posts_url, params: {
      context_blog_id: user.blog.id,
      post: { title: "New Post", content: "New content", open_graph_image: image }
    }

    assert_response :unprocessable_entity
  end

  test "should not create post when form blog context does not match session blog" do
    assert_no_difference("@user.blog.posts.count") do
      post app_posts_url, params: {
        context_blog_id: users(:joel).blog.id,
        post: { title: "New Post", content: "New content" }
      }
    end

    assert_response :unprocessable_entity
    assert_includes response.body, "Your browser session changed while you were editing."
    assert_includes response.body, "New Post"
  end

  test "should not create post when form blog context is missing" do
    assert_no_difference("@user.blog.posts.count") do
      post app_posts_url, params: {
        post: { title: "New Post", content: "New content" }
      }
    end

    assert_response :unprocessable_entity
    assert_includes response.body, "Your browser session changed while you were editing."
    assert_includes response.body, "New Post"
  end

  test "should show edit post page for published post" do
    get edit_app_post_url(@user.blog.posts.published.first)

    assert_response :success
    assert_select "form#post-form" do
      assert_select "button[type=submit]", text: /Update Post/
      assert_select "button[type=submit]" do |elements|
        assert_match "Unpublish", elements.first.text
      end
    end
  end

  test "should show edit post page for draft post" do
    get edit_app_post_url(@user.blog.posts.draft.first)

    assert_response :success
    assert_select "form#post-form" do
      assert_select "button[type=submit]", text: /Publish Post/
      assert_select "button[type=submit]" do |elements|
        assert_match "Update Draft", elements.first.text
      end
    end
  end

  test "should update post" do
    patch app_post_url(@user.blog.posts.first), params: {
      post: {
        title: "New Title",
        content: "New content",
        published_at: 1.month.ago.to_date,
        canonical_url: "https://example.com"
      }
    }

    assert_redirected_to app_post_url(@user.blog.posts.first)
    assert_equal "New Title", @user.blog.posts.first.title
    assert_equal "New content", @user.blog.posts.first.content.to_s.strip
    assert_equal 1.month.ago.to_date, @user.blog.posts.first.published_at
    assert_equal "https://example.com", @user.blog.posts.first.canonical_url
  end

  test "post info shows by default" do
    login_as users(:joel)

    get app_posts_url

    assert_response :success
    assert_select "form[action=?] button", app_posts_details_path, text: "Hide details"
  end

  test "the details toggle survives a search" do
    login_as users(:joel)

    get app_posts_url(search: "photography")

    assert_response :success
    assert_select "form[action=?]", app_posts_details_path(search: "photography")
  end

  test "post info can be turned off and is remembered" do
    login_as users(:joel)

    delete app_posts_details_url
    assert_redirected_to app_posts_path

    get app_posts_url
    assert_response :success
    assert_select "form[action=?] button", app_posts_details_path, text: "Show details",
      message: "the preference should survive the next visit"
  end

  # A GET that wrote the preference was prefetched by Turbo on hover, so the
  # details turned themselves off as soon as the cursor crossed the button.
  test "visiting the index never writes the preference" do
    login_as users(:joel)

    delete app_posts_details_url
    get app_posts_url(info: "on")

    assert_response :success
    assert_select "form[action=?] button", app_posts_details_path, text: "Show details"
  end

  test "turning post info back on clears the preference" do
    login_as users(:joel)

    delete app_posts_details_url
    post app_posts_details_url
    get app_posts_url

    assert_response :success
    assert_select "form[action=?] button", app_posts_details_path, text: "Hide details"
  end

  # The moderation screen can only reach posts that already have a comment, so
  # closing a thread pre-emptively has to be possible from the editor.
  test "closes and reopens comments on a post with no comments" do
    login_as users(:joel)
    target = posts(:two)
    assert_equal 0, target.comments_count

    patch app_post_url(target), params: { post: { comments_closed: "1" } }
    assert_not target.reload.comments_open?

    patch app_post_url(target), params: { post: { comments_closed: "0" } }
    assert target.reload.comments_open?
    assert_nil target.comments_closed_at
  end

  test "re-closing a thread keeps the original closing time" do
    login_as users(:joel)
    target = posts(:two)
    target.close_comments!
    closed_at = target.comments_closed_at

    patch app_post_url(target), params: { post: { comments_closed: "1" } }

    assert_in_delta closed_at, target.reload.comments_closed_at, 1.second
  end

  test "ignores comments_closed when the blog has comments off" do
    login_as users(:joel)
    blogs(:joel).update!(comments_enabled: false)

    patch app_post_url(posts(:two)), params: { post: { comments_closed: "1" } }

    assert posts(:two).reload.comments_open?
  end

  test "should update post with open graph image" do
    user = users(:joel)
    login_as user
    post = user.blog.posts.first
    image = fixture_file_upload("avatar.png", "image/png")

    patch app_post_url(post), params: { post: { open_graph_image: image } }

    assert_redirected_to app_post_url(post)
    assert post.reload.open_graph_image.attached?
  end

  test "an open graph image that is not an image is refused" do
    user = users(:joel)
    login_as user
    post = user.blog.posts.first

    patch app_post_url(post), params: { post: { open_graph_image: fixture_file_upload("document.pdf", "image/png") } }

    assert_response :unprocessable_entity
    assert_not post.reload.open_graph_image.attached?
  end

  test "should update post with open_graph_image_suppressed" do
    user = users(:joel)
    login_as user
    post = user.blog.posts.first

    patch app_post_url(post), params: { post: { open_graph_image_suppressed: true } }

    assert_redirected_to app_post_url(post)
    assert post.reload.open_graph_image_suppressed?
  end

  test "should carry the page through the edit form rather than the session" do
    get edit_app_post_url(@user.blog.posts.first, page: 3)

    assert_select "input[type=hidden][name=page][value='3']"
  end

  test "should update a draft and return to the page it was edited from" do
    patch app_post_url(posts(:vivian_draft)), params: {
      page: 3,
      post: {
        title: "Updated Title",
        content: "Updated content",
        status: "draft"
      }
    }

    assert_redirected_to app_posts_url(page: 3, tab: "drafts")
    assert_equal "Updated Title", posts(:vivian_draft).reload.title
  end

  test "should create post with tags" do
    assert_difference("Post.count") do
      post app_posts_url, params: {
        context_blog_id: @user.blog.id,
        post: {
          title: "Post with Tags",
          content: "Content about Rails and JavaScript",
          tags_string: "rails, javascript, web-development"
        }
      }
    end

    created_post = @user.blog.posts.last
    assert_equal [ "javascript", "rails", "web-development" ], created_post.tag_list
    assert_equal "javascript, rails, web-development", created_post.tags_string
    assert_redirected_to app_post_url(Post.last)
  end

  test "should update post with tags" do
    post = posts(:three) # This is vivian's post

    patch app_post_url(post), params: {
      post: {
        title: "Updated Post",
        content: "Updated content",
        tags_string: "ruby, rails, updated"
      }
    }

    post.reload
    assert_equal [ "rails", "ruby", "updated" ], post.tag_list
    assert_redirected_to app_post_url(post)
  end

  test "should preserve tags on validation errors" do
    post app_posts_url, params: {
      context_blog_id: @user.blog.id,
      post: {
        title: "Invalid Post",
        content: "", # Invalid - content is required
        tags_string: "rails, javascript"
      }
    }

    assert_response :unprocessable_entity
    # The form should render with the tags input field (even if hidden) containing the submitted tags (sorted)
    assert_select "input[name='post[tags_string]']" do |elements|
      assert_equal "javascript, rails", elements.first.attr("value")
    end
  end

  # Search functionality tests

  test "should search posts by title" do
    @user.blog.posts.create!(title: "Rails Tutorial", content: "Learning Rails")
    @user.blog.posts.create!(title: "Python Guide", content: "Learning Python")
    @user.blog.posts.create!(title: "JavaScript Basics", content: "Learning JS")

    get app_posts_path(search: "Rails")

    assert_response :success
    assert_includes @response.body, "Rails Tutorial"
    assert_not_includes @response.body, "Python Guide"
    assert_not_includes @response.body, "JavaScript Basics"
  end

  test "should search posts by content" do
    @user.blog.posts.create!(title: "Tutorial One", content: "This covers Ruby programming")
    @user.blog.posts.create!(title: "Tutorial Two", content: "This covers Python programming")

    get app_posts_path(search: "Ruby")

    assert_response :success
    assert_includes @response.body, "Tutorial One"
    assert_not_includes @response.body, "Tutorial Two"
  end

  test "should search posts by tags" do
    @user.blog.posts.create!(title: "Web Dev Post", content: "About development", tags_string: "rails, backend")
    @user.blog.posts.create!(title: "Mobile Post", content: "About mobile apps", tags_string: "ios, swift")

    get app_posts_path(search: "rails")

    assert_response :success
    assert_includes @response.body, "Web Dev Post"
    assert_not_includes @response.body, "Mobile Post"
  end

  test "index titles image-only posts with one rich text query" do
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")
    image = ActionText::Attachment.from_attachable(blob, caption: "Harbour at dusk").to_html
    @user.blog.posts.create!(content: image)
    @user.blog.posts.create!(content: image)

    assert_queries_match(/action_text_rich_texts/, count: 1) { get app_posts_path }
    assert_select "span", text: "Harbour at dusk", count: 2
  end

  test "index links to the tag management screen" do
    get app_posts_path

    assert_select "a[href=?]", app_posts_tags_path
  end

  test "should filter posts by tag" do
    @user.blog.posts.create!(title: "Photo Post", content: "Photos", tags_string: "photo")
    @user.blog.posts.create!(title: "Photography Post", content: "Photos", tags_string: "photography")

    get app_posts_path(tag: "photo")

    assert_response :success
    assert_includes @response.body, "Photo Post"
    assert_not_includes @response.body, "Photography Post"
  end

  test "should search drafts as well as published posts" do
    @user.blog.posts.create!(title: "Published Rails Post", content: "Published content", tags_string: "rails")
    @user.blog.posts.create!(title: "Draft Rails Post", content: "Draft content", tags_string: "rails", status: :draft)

    get app_posts_path(search: "rails")

    assert_response :success
    assert_includes @response.body, "Published Rails Post"

    get app_posts_path(search: "rails", tab: "drafts")

    assert_response :success
    assert_includes @response.body, "Draft Rails Post"
  end

  test "should match only posts containing every search word" do
    login_as users(:joel)
    blogs(:joel).posts.update_search_vectors

    get app_posts_path(search: "Street Photography")

    assert_response :success
    assert_select "body", text: /The Art of Street Photography/
    assert_select "body", text: /The Beauty of Landscape Photography/, count: 0
  end

  test "should match only the exact phrase when the search is quoted" do
    login_as users(:joel)

    get app_posts_path(search: '"Landscape Photography"')

    assert_response :success
    assert_select "body", text: /The Beauty of Landscape Photography/
    assert_select "body", text: /The Art of Street Photography/, count: 0
  end

  test "should handle empty search parameter" do
    @user.blog.posts.create!(title: "Test Post", content: "Test content")

    get app_posts_path(search: "")

    assert_response :success
    assert_includes @response.body, "Test Post"
  end

  test "searching keeps drafts on their own tab" do
    @user.blog.posts.update_search_vectors

    get app_posts_path(search: "post", tab: "drafts")
    assert_includes @response.body, posts(:vivian_draft).title

    get app_posts_path(search: "post")
    assert_includes @response.body, posts(:three).title
    assert_not_includes @response.body, posts(:vivian_draft).title
  end

  test "each tab counts its own search results" do
    @user.blog.posts.update_search_vectors

    get app_posts_path(search: "post")

    assert_select "#posts p", text: /1 post matching/
    assert_select "a.btn-group-item", text: /Drafts\s+1/
  end

  test "should sort drafts by published_at or updated_at" do
    # Create a draft with an old published date (simulating an unpublished old post)
    # This should appear last because 1.year.ago < Time.current
    old_draft = @user.blog.posts.create!(
      title: "Old Draft",
      content: "Content",
      status: :draft,
      published_at: 1.year.ago,
      created_at: 1.year.ago,
      updated_at: Time.current # Recently edited, but published date is old
    )

    # Create a new draft (no published date)
    # This should appear first because Time.current (updated_at) > 1.year.ago
    new_draft = @user.blog.posts.create!(
      title: "New Draft",
      content: "Content",
      status: :draft,
      published_at: nil,
      created_at: 1.hour.ago,
      updated_at: 1.hour.ago
    )

    get app_posts_path(tab: "drafts")

    assert_response :success
    assert_select "#draft_posts" do
      # Verify order: New Draft (newer effective date) then Old Draft (older effective date)
      assert_match(/New Draft.*Old Draft/m, @response.body)
    end
  end

  test "should show emailed icon for posts in delivered digests" do
    post = @user.blog.posts.create!(title: "Emailed Post", content: "Content")
    digest = PostDigest.create!(blog: @user.blog, kind: :individual, delivered_at: Time.current)
    digest.digest_posts.create!(post: post)

    get app_posts_url

    assert_response :success
    assert_select "svg title", text: "Emailed to subscribers"
  end

  test "should show private icon for hidden posts" do
    @user.blog.posts.create!(title: "Hidden Post", content: "Content", hidden: true)

    get app_posts_url

    assert_response :success
    assert_select "svg title", text: "Private post"
  end

  test "app area should not route on custom domain" do
    post = posts(:four)
    login_as post.blog.user

    get app_posts_url, headers: { "HOST" => post.blog.custom_domain }

    assert_response :not_found
  end

  test "should link a draft to its shareable preview on the blog" do
    draft = posts(:vivian_draft)

    get app_posts_url(tab: "drafts")

    assert_select "a[title='Preview draft'][href=?]", blog_post_preview_url(draft.signed_id(purpose: :preview), host: draft.blog.host)
  end


  test "should refuse hand-crafted attachment HTML once the upload allowance is used" do
    fill_upload_quota(@user, UploadQuota::FREE_LIMIT)

    assert_no_difference("@user.blog.posts.count") do
      post app_posts_url, params: {
        context_blog_id: @user.blog.id,
        post: { title: "Sneaky", content: image_attachment_html(1) }
      }
    end

    assert_response :unprocessable_entity
  end
end
