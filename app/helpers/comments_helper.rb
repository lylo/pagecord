module CommentsHelper
  def comments_frame_id(post, page = 1)
    page > 1 ? "comments_#{post.token}_page_#{page}" : "comments_#{post.token}"
  end

  # The time rather than the id, which would show how many comments Pagecord has
  def comment_anchor(comment)
    "comment-#{comment.created_at.to_i}"
  end

  def comment_text(comment, blog)
    return comment.message unless comment.author? && blog.user.subscribed?

    auto_link(h(comment.message), link: :urls, html: { target: "_blank", rel: "nofollow noopener" })
  end
end
