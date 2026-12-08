require "test_helper"

class Blogs::ContactMessagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @blog = blogs(:joel)
    @user = @blog.user
    host! "#{@blog.subdomain}.pagecord.localhost"
    post blog_form_nonce_path
  end

  test "should create contact message for premium user" do
    assert @user.has_premium_access?

    assert_difference "Blog::ContactMessage.count", 1 do
      post contact_messages_path,
        params: {
          contact_message: { name: "Test User", email: "test@example.com", message: "Hello!" },
          rendered_at: signed_rendered_at(10.seconds.ago)
        },
        headers: { "User-Agent" => "Mozilla/5.0", "Referer" => "https://blog.example.com/contact" },
        as: :turbo_stream
    end

    assert_response :success
    assert_enqueued_with job: SendContactMessageJob, args: [ Blog::ContactMessage.last.id, "127.0.0.1", "Mozilla/5.0", "https://blog.example.com/contact" ]
  end

  test "should return 422 for non-premium user" do
    @user.subscription.destroy
    @user.update!(created_at: 30.days.ago)

    assert_not @user.reload.has_premium_access?

    assert_no_difference "Blog::ContactMessage.count" do
      post contact_messages_path,
        params: {
          contact_message: { name: "Test User", email: "test@example.com", message: "Hello!" },
          rendered_at: signed_rendered_at(10.seconds.ago)
        }
    end

    assert_response :unprocessable_entity
  end

  test "should block honeypot submissions" do
    assert_no_difference "Blog::ContactMessage.count" do
      post contact_messages_path,
        params: {
          contact_message: { name: "Test User", email: "test@example.com", message: "Hello!" },
          email_confirmation: "spam@example.com",
          rendered_at: signed_rendered_at(10.seconds.ago)
        }
    end

    assert_response :forbidden
  end

  test "should block fast form submissions" do
    assert_no_difference "Blog::ContactMessage.count" do
      post contact_messages_path,
        params: {
          contact_message: { name: "Test User", email: "test@example.com", message: "Hello!" },
          rendered_at: signed_rendered_at(Time.current)
        }
    end

    assert_response :forbidden
  end

  test "should show error for invalid message" do
    assert_no_difference "Blog::ContactMessage.count" do
      post contact_messages_path,
        params: {
          contact_message: { name: "", email: "invalid", message: "" },
          rendered_at: signed_rendered_at(10.seconds.ago)
        },
        as: :turbo_stream
    end

    assert_response :success
  end
end
