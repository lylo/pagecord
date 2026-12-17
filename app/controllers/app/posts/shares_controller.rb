class App::Posts::SharesController < App::BaseController
  before_action :set_post

  def create
    @post.share_now if @post.shareable?
    redirect_to edit_app_post_path(@post)
  end

  def destroy
    @post.shares.pending.destroy_all
    redirect_to edit_app_post_path(@post)
  end

  private
    def set_post
      @post = @blog.posts.kept.find_by!(token: params[:post_token])
    end
end
