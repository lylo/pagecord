class App::Posts::SyndicationsController < App::BaseController
  before_action :set_post
  before_action :require_syndication, except: :show

  def show
    render partial: "app/posts/syndication_banner"
  end

  def create
    @post.syndicate_now
    redirect_to edit_app_post_path(@post)
  end

  def destroy
    @post.syndications.undelivered.each(&:cancel)
    redirect_to edit_app_post_path(@post)
  end

  private
    def set_post
      @post = @blog.posts.kept.find_by!(token: params[:post_token])
    end

    def require_syndication
      redirect_to edit_app_post_path(@post) unless current_features.enabled?(:syndication)
    end
end
