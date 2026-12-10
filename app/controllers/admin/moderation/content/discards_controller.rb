class Admin::Moderation::Content::DiscardsController < Admin::BaseController
  def create
    post = Post.find_by!(token: params[:content_id])
    post.discard!
    post.blog.update!(home_page_id: nil) if post.home_page?

    redirect_to admin_moderation_content_index_path, notice: "Post discarded"
  end
end
