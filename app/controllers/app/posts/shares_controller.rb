class App::Posts::SharesController < App::BaseController
  before_action :set_post
  before_action :require_sharing, except: :show

  def show
    render partial: "app/posts/share_banner"
  end

  def create
    @post.share_now
    redirect_to edit_app_post_path(@post)
  end

  def destroy
    @post.shares.undelivered.each(&:cancel)
    redirect_to edit_app_post_path(@post)
  end

  private
    def set_post
      @post = @blog.posts.kept.find_by!(token: params[:post_token])
    end

    def require_sharing
      redirect_to edit_app_post_path(@post) unless current_features.enabled?(:sharing)
    end
end
