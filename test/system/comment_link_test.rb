require "application_system_test_case"

class CommentLinkTest < ApplicationSystemTestCase
  setup do
    @post = posts(:one)
    use_subdomain(@post.blog.subdomain)

    now = Time.current
    Post::Comment.insert_all!(Array.new(Blogs::Posts::CommentsController::PAGE_SIZE + 1) { |i| { post_id: @post.id, name: "Reader #{i}", message: "Comment #{i}", approved_at: now, created_at: now + i.seconds, updated_at: now } })
    @latest = @post.comments.chronologically.last
  end

  test "a link to a comment opens the comments at that one" do
    visit "#{blog_post_path(@post.slug)}#comment-#{@latest.created_at.to_i}"

    assert_text @latest.message, wait: 5
    assert in_view?(@latest)
    assert_no_selector ".comments-more"
  end

  test "opening the comments yourself loads one page" do
    visit blog_post_path(@post.slug)
    assert_no_selector ".comment"

    find("button.comment-link").click

    assert_selector ".comments-more", wait: 5
    assert_no_text @latest.message
  end

  test "a link to a deleted comment opens the comments" do
    visit "#{blog_post_path(@post.slug)}#comment-1"

    assert_text @latest.message, wait: 5
  end

  test "a comment's date puts its link in the address bar" do
    visit blog_post_path(@post.slug)
    find("button.comment-link").click

    reply = post_comments(:author_reply)
    within("#comment-#{reply.created_at.to_i}", wait: 5) { find(".comment-permalink").click }

    assert_equal "comment-#{reply.created_at.to_i}", URI.parse(current_url).fragment
    assert_text reply.message
  end

  private

    def in_view?(comment)
      page.document.synchronize(5) do
        top = evaluate_script("document.getElementById('comment-#{comment.created_at.to_i}').getBoundingClientRect().top")
        visible = top >= 0 && top < evaluate_script("innerHeight")
        raise Capybara::ElementNotFound, "comment is at #{top}" unless visible
      end
      true
    end
end
