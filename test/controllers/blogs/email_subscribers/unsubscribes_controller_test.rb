require "test_helper"

class Blogs::EmailSubscribers::UnsubscribesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @blog = blogs(:joel)
    host! "#{@blog.subdomain}.#{Rails.application.config.x.domain}"
  end

  test "should unsubscribe email subscription" do
    assert_difference -> { @blog.email_subscribers.count }, -1 do
      post email_subscriber_unsubscribe_path(token: @blog.email_subscribers.first.token)
    end

    assert_response :success
    assert_includes @response.body, "You&#39;re now unsubscribed"
  end

  test "should fail gracefully with invalid token" do
    post email_subscriber_unsubscribe_path(token: "unknown")
    assert_redirected_to root_path
    assert_equal "No email subscription found", flash[:alert]
  end

  test "should unsubscribe via one click without CSRF token" do
    assert_difference -> { @blog.email_subscribers.count }, -1 do
      post email_subscriber_one_click_unsubscribe_path(token: @blog.email_subscribers.first.token)
    end

    assert_response :success
    assert_empty response.body
  end

  test "the unsubscribe page moves to the subscriber's own blog from another host" do
    token = @blog.email_subscribers.first.token
    host! "#{blogs(:annie).subdomain}.#{Rails.application.config.x.domain}"

    get email_subscriber_unsubscribe_path(token: token)

    assert_redirected_to "http://#{@blog.host}/email_subscribers/#{token}/unsubscribe"
  end

  test "one click unsubscribe works from a host the blog no longer uses" do
    token = @blog.email_subscribers.first.token
    host! "renamed.#{Rails.application.config.x.domain}"

    assert_difference -> { @blog.email_subscribers.count }, -1 do
      post email_subscriber_one_click_unsubscribe_path(token: token)
    end

    assert_response :success
  end

  test "should show unsubscribe page for a password protected blog without the password" do
    @blog.update!(password: "letmein")

    get email_subscriber_unsubscribe_path(token: @blog.email_subscribers.first.token)

    assert_response :success
  end

  test "should unsubscribe from a password protected blog without the password" do
    @blog.update!(password: "letmein")

    assert_difference -> { @blog.email_subscribers.count }, -1 do
      post email_subscriber_one_click_unsubscribe_path(token: @blog.email_subscribers.first.token)
    end

    assert_response :success
  end
end
