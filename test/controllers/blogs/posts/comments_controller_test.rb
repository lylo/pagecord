require "test_helper"

class Blogs::Posts::CommentsControllerTest < ActionDispatch::IntegrationTest
  include CommentsHelper

  setup do
    @post = posts(:one)
    host! "#{@post.blog.subdomain}.#{Rails.application.config.x.domain}"
    post blog_form_nonce_path
  end

  test "the post page shows the comment icon, a count and an empty frame" do
    get blog_post_path(@post.slug)

    assert_response :success
    assert_select "a[href=?]", post_comments_path(@post), count: 0 # crawlable links invite Googlebot
    assert_select "form.comment-link-form[action=?][method=get]", post_comments_path(@post)
    assert_select "button.comment-link"
    assert_select ".comment-count", text: "3"
    assert_select "turbo-frame##{comments_frame_id(@post)}:empty"
  end

  test "the post page shows nothing when the thread was never open" do
    @post.comments.destroy_all
    @post.close_comments!
    @post.blog.update!(reply_by_email: false)

    get blog_post_path(@post.slug)

    assert_response :success
    assert_select ".comment-link", count: 0
    assert_select "turbo-frame##{comments_frame_id(@post)}", count: 0
  end

  test "loads the comments frame with approved comments and a form" do
    get post_comments_path(@post)

    assert_response :success
    assert_select "turbo-frame##{comments_frame_id(@post)}"
    assert_select "form[action=?]", post_comments_path(@post)
    assert_select ".comment", 3 # two approved comments and the author's reply
    assert_select ".comment-message", text: /Great post/
  end

  test "each comment's date links to it" do
    comment = post_comments(:author_reply)
    anchor = "comment-#{comment.created_at.to_i}"

    get post_comments_path(@post)

    assert_select "article##{anchor} > .comment-meta a.comment-permalink[href=?]", "#{blog_post_path(@post.slug)}##{anchor}"
  end

  test "renders Turnstile in the comment form when enabled" do
    with_turnstile_enabled do
      get post_comments_path(@post)
    end

    assert_response :success
    assert_select ".cf-turnstile"
  end

  test "a later page renders only its own frame" do
    now = Time.current
    Post::Comment.insert_all!(Array.new(Blogs::Posts::CommentsController::PAGE_SIZE) { |i| { post_id: @post.id, name: "R#{i}", message: "C#{i}", approved_at: now, created_at: now, updated_at: now } })

    get post_comments_path(@post, page: 2)

    assert_response :success
    assert_select "turbo-frame##{comments_frame_id(@post, 2)}"
    assert_select "form", count: 0, message: "the form belongs on the first page only"
  end

  # Nothing turns a comment body into markup, so a spammer can't drop a followed
  # link into someone else's page.
  test "renders a comment body as plain text" do
    @post.comments.create!(name: "Spammer", approved_at: Time.current,
      message: %(Buy <a href="https://spam.example">cheap pills</a>))

    get post_comments_path(@post)

    assert_response :success
    assert_select ".comment-message a", count: 0
    assert_select ".comment-message", text: /<a href="https:\/\/spam\.example">/
  end

  test "links web addresses in the author's replies only" do
    post_comments(:approved).update!(message: "See https://example.com/reader")
    post_comments(:author_reply).update!(message: "<b>See</b> https://example.com/?a=1&b=2")

    get post_comments_path(@post)

    assert_select ".comment-message a", count: 1
    assert_select ".comment-by-author .comment-message a[href=?][rel=?][target=_blank]", "https://example.com/?a=1&b=2", "nofollow noopener"
    assert_select ".comment-message b", count: 0
  end

  test "does not link web addresses in the author's replies on a trial" do
    @post.blog.user.subscription.destroy!
    @post.blog.user.update!(trial_ends_at: 1.week.from_now)
    post_comments(:author_reply).update!(message: "See https://example.com")

    get post_comments_path(@post)

    assert_select ".comment-by-author .comment-message", text: "See https://example.com"
    assert_select ".comment-message a", count: 0
  end

  test "does not leak pending comments" do
    get post_comments_path(@post)

    assert_response :success
    assert_select ".comment-message", text: /35mm/, count: 0
  end

  test "is not found when the blog has comments disabled" do
    @post.blog.update!(comments_enabled: false)

    get post_comments_path(@post)

    assert_response :not_found
  end

  test "loads comments for a hidden published post shared by direct link" do
    get post_comments_path(posts(:joel_hidden))

    assert_response :success
    assert_select "form[action=?]", post_comments_path(posts(:joel_hidden))
  end

  test "is not found for a draft post" do
    get post_comments_path(posts(:joel_draft))

    assert_response :not_found
  end

  test "is not found for a future post" do
    future = @post.blog.posts.create!(
      title: "Future post",
      content: "Not yet",
      status: :published,
      published_at: 1.day.from_now
    )

    get post_comments_path(future)

    assert_response :not_found
  end

  test "is not found for a discarded post" do
    @post.discard!

    get post_comments_path(@post)

    assert_response :not_found
  end

  test "a closed thread still shows its comments but no form" do
    @post.close_comments!

    get post_comments_path(@post)

    assert_response :success
    assert_select ".comment", 3
    assert_select "form[action=?]", post_comments_path(@post), count: 0
  end

  test "creates a pending comment and queues the spam check" do
    assert_difference "Post::Comment.count", 1 do
      post post_comments_path(@post), params: comment_params.merge(spam_prevention_params(@post))
    end

    assert_response :success
    assert_enqueued_jobs 1, only: CheckPostCommentJob
    assert_not Post::Comment.last.approved?
    assert_equal 3, @post.reload.comments_count, "a pending comment must not change the public count"
  end

  test "does not create a comment on a closed thread" do
    @post.close_comments!

    assert_no_difference "Post::Comment.count" do
      post post_comments_path(@post), params: comment_params.merge(spam_prevention_params(@post))
    end

    assert_response :not_found
  end

  test "does not create a comment with a mismatched form token" do
    params = comment_params.merge(spam_prevention_params(posts(:two)))

    assert_no_difference "Post::Comment.count" do
      post post_comments_path(@post), params: params
    end

    assert_response :unprocessable_entity
  end

  test "a rejected submission shows no comments when the blog has comments disabled" do
    @post.blog.update!(comments_enabled: false)

    post post_comments_path(@post), params: comment_params.merge(email_confirmation: "bot@example.com")

    assert_response :not_found
  end

  test "does not create a comment when the honeypot is populated" do
    params = comment_params.merge(spam_prevention_params(@post)).merge(email_confirmation: "bot@example.com")

    assert_no_difference "Post::Comment.count" do
      post post_comments_path(@post), params: params
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame##{comments_frame_id(@post)}", message: "the frame must survive a rejection"
  end

  test "does not create a comment when Turnstile fails" do
    with_turnstile_enabled do
      Turnstile.stubs(:verify?).returns(false)

      assert_no_difference "Post::Comment.count" do
        post post_comments_path(@post), params: comment_params.merge(spam_prevention_params(@post))
      end
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame##{comments_frame_id(@post)}", message: "the frame must survive a rejected challenge"
  end

  test "does not create a comment submitted too quickly" do
    params = comment_params.merge(
      form_token: @post.signed_id(purpose: :comment_form),
      rendered_at: signed_rendered_at(1.second.ago)
    )

    assert_no_difference "Post::Comment.count" do
      post post_comments_path(@post), params: params
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame##{comments_frame_id(@post)}", message: "the frame must survive a rejection"
  end

  # The shared too_many_requests page has no turbo-frame in it, so without an
  # override the reader is left with an empty frame.
  test "a rate limited submission still returns a usable frame" do
    Blogs::Posts::CommentsController.any_instance.stubs(:create).raises(ActionController::TooManyRequests)

    post post_comments_path(@post), params: comment_params.merge(spam_prevention_params(@post))

    assert_response :unprocessable_entity
    assert_select "turbo-frame##{comments_frame_id(@post)}"
    assert_select ".comment-notice", text: I18n.t("comments.rejected")
  end

  test "re-renders the frame with errors when the comment is invalid" do
    params = { comment: { name: "", message: "" } }.merge(spam_prevention_params(@post))

    assert_no_difference "Post::Comment.count" do
      post post_comments_path(@post), params: params
    end

    assert_response :unprocessable_entity
    assert_select ".form-error"
  end

  private

    def comment_params
      {
        comment: {
          name: "Test Reader",
          link: "https://example.com",
          message: "This is a test comment."
        }
      }
    end

    def spam_prevention_params(post)
      {
        form_token: post.signed_id(purpose: :comment_form),
        rendered_at: signed_rendered_at(10.seconds.ago)
      }
    end
end
