require "test_helper"

class Blogs::Posts::RepliesControllerTest < ActionDispatch::IntegrationTest
  include CommentsHelper

  setup do
    @post = posts(:one)
    host! "#{@post.blog.subdomain}.#{Rails.application.config.x.domain}"
    post blog_form_nonce_path
  end

  test "the post page opens the reply form in the comments frame" do
    @post.blog.update!(comments_enabled: false)

    get blog_post_path(@post.slug)

    assert_response :success
    assert_select "a[href=?]", new_post_reply_path(@post), count: 0
    assert_select "form.reply-by-email-form[action=?][method=get][data-turbo-frame=?]", new_post_reply_path(@post), comments_frame_id(@post)
    assert_select "turbo-frame##{comments_frame_id(@post)}:empty"
  end

  test "should get new reply form" do
    get new_post_reply_path(@post), headers: { "Turbo-Frame" => comments_frame_id(@post) }
    assert_response :success
    assert_select "body", count: 0
    assert_select "turbo-frame##{comments_frame_id(@post)} form[action=?]", post_replies_path(@post)
    assert_select "textarea#reply_message.autogrow"
  end

  test "a malformed render time gets a fresh form" do
    get new_post_reply_path(@post, rendered_at: [ "x" ]), headers: { "Turbo-Frame" => comments_frame_id(@post) }

    assert_response :success
    assert_select "input[name=rendered_at]"
  end

  test "the reply form outside the frame goes to the post" do
    get new_post_reply_path(@post)

    assert_redirected_to blog_post_path(@post.slug)
  end

  test "a deleted post has no reply form" do
    @post.discard!

    get new_post_reply_path(@post)

    assert_response :not_found
  end

  test "should get new reply form for custom domain" do
    post = posts(:four)

    get new_post_reply_url(post, host: post.blog.custom_domain), headers: { "Turbo-Frame" => comments_frame_id(post) }

    assert_response :success
    assert_select "form[action=?]", post_replies_path(post)
  end

  test "there is no reply form if reply by email is disabled" do
    @post.blog.update(reply_by_email: false)
    get new_post_reply_path(@post)
    assert_response :not_found
  end

  test "should create reply and send email" do
    assert_difference("Post::Reply.count", 1) do
      params = reply_params.merge(spam_prevention_params(@post))

      post post_replies_path(@post), params: params
    end

    assert_enqueued_jobs 1, only: SendPostReplyJob
    assert_response :success
    assert_select "turbo-frame##{comments_frame_id(@post)} .comment-notice", text: I18n.t("email_form.success_message")
    assert_select "form", count: 0
  end

  test "should not create reply with invalid data" do
    params = reply_params.merge({ reply: { email: "" } }).merge(spam_prevention_params(@post))

    assert_no_difference("Post::Reply.count") do
      post post_replies_path(@post), params: params
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame##{comments_frame_id(@post)} span", text: /Email can't be blank/
    assert_select "input[name=form_token][value=?]", @post.signed_id(purpose: :reply_form)
  end

  test "should not create reply with a form token for a different post" do
    params = reply_params.merge(spam_prevention_params(posts(:two)))

    assert_no_difference("Post::Reply.count") do
      post post_replies_path(@post), params: params
    end

    assert_response :unprocessable_entity
  end

  test "should not create reply if honeypot field is populated" do
    assert_no_difference("Post::Reply.count") do
      params = reply_params.merge(email_confirmation: "test@test.com")

      post post_replies_path(@post), params: params
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame##{comments_frame_id(@post)} .comment-notice", text: I18n.t("comments.rejected")
  end

  test "a rejected reply with a malformed body is a bad request" do
    post post_replies_path(@post), params: { reply: "malformed", email_confirmation: "test@test.com" }

    assert_response :bad_request
  end

  test "a reply with a malformed body is a bad request" do
    post post_replies_path(@post), params: spam_prevention_params(@post).merge(reply: "malformed")

    assert_response :bad_request
  end

  test "a reply sent without the form nonce comes back with its message" do
    freeze_time
    cookies.delete(SpamPrevention::FORM_NONCE_COOKIE)

    assert_no_difference("Post::Reply.count") do
      post post_replies_path(@post), params: reply_params.merge(spam_prevention_params(@post))
    end

    assert_response :unprocessable_entity
    assert_select ".comment-notice", text: I18n.t("comments.rejected")
    assert_select "turbo-frame##{comments_frame_id(@post)} textarea#reply_message", text: "This is a test message."
    assert_equal 10.seconds.ago.to_i, rendered_at(css_select("input[name=rendered_at]").first["value"])
  end

  test "a rejected reply to a blog without reply by email is not found" do
    @post.blog.update!(reply_by_email: false)

    post post_replies_path(@post), params: reply_params.merge(email_confirmation: "test@test.com")

    assert_response :not_found
  end

  test "a reply that fails Turnstile comes back with its message" do
    with_turnstile_enabled do
      Turnstile.stubs(:verify?).returns(false)

      assert_no_difference("Post::Reply.count") do
        post post_replies_path(@post), params: reply_params.merge(spam_prevention_params(@post))
      end
    end

    assert_response :unprocessable_entity
    assert_select ".comment-notice", text: I18n.t("comments.rejected")
    assert_select "turbo-frame##{comments_frame_id(@post)} textarea#reply_message", text: "This is a test message."
  end

  test "a rate limited reply still returns a usable frame" do
    Blogs::Posts::RepliesController.any_instance.stubs(:create).raises(ActionController::TooManyRequests)

    post post_replies_path(@post), params: reply_params.merge(spam_prevention_params(@post))

    assert_response :too_many_requests
    assert_select "turbo-frame##{comments_frame_id(@post)} .comment-notice", text: I18n.t("email_form.rate_limit_message")
  end

  test "a rate limited request for the form gets no body" do
    Blogs::Posts::RepliesController.any_instance.stubs(:new).raises(ActionController::TooManyRequests)

    get new_post_reply_path(@post)

    assert_response :too_many_requests
    assert_empty response.body
  end

  test "should not serve the reply form for a lapsed subscriber" do
    blog = blogs(:joel)
    blog.update!(reply_by_email: true)
    blog.user.subscription.update!(next_billed_at: 1.day.ago)

    get new_post_reply_path(post_token: posts(:one).token)

    assert_response :not_found
  end

  test "should not serve the reply form for a free blog" do
    blog = blogs(:vivian)
    blog.update!(reply_by_email: true)
    host_subdomain! blog.subdomain

    get new_post_reply_path(post_token: blog.posts.visible.first.token)

    assert_response :not_found
  end

  private

    def rendered_at(signed)
      Rails.application.message_verifier(:spam_prevention).verified(signed)
    end

    def reply_params
      {
        reply: {
          name: "Test User",
          email: "test@example.com",
          subject: "Test Subject",
          message: "This is a test message."
        }
      }
    end

    def spam_prevention_params(post)
      {
        form_token: post.signed_id(purpose: :reply_form),
        rendered_at: signed_rendered_at(10.seconds.ago)
      }
    end
end
