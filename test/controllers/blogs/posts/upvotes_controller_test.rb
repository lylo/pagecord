require "test_helper"

class Blogs::Posts::UpvotesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @post = posts(:one)
    host! "#{@post.blog.subdomain}.#{Rails.application.config.x.domain}"
  end

  test "should create upvote" do
    assert_difference("Upvote.count", 1) do
      post post_upvotes_path(@post), as: :turbo_stream
    end
    assert_response :success
  end

  test "should not create duplicate upvote" do
    post post_upvotes_path(@post), as: :turbo_stream

    assert_no_difference("Upvote.count") do
      post post_upvotes_path(@post), as: :turbo_stream
    end
    assert_response :success
  end

  test "counts upvotes from different addresses separately" do
    assert_difference("Upvote.count", 2) do
      post post_upvotes_path(@post), as: :turbo_stream, env: { "REMOTE_ADDR" => "203.0.113.1" }
      post post_upvotes_path(@post), as: :turbo_stream, env: { "REMOTE_ADDR" => "203.0.113.2" }
    end
  end

  test "should not create an upvote for a post that is no longer published" do
    @post.update!(status: :draft)

    assert_no_difference("Upvote.count") do
      post post_upvotes_path(@post), as: :turbo_stream
    end
    assert_response :not_found
  end
end
