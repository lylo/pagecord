class App::Blogs::RestorationsController < App::BaseController
  def create
    blog = Current.user.all_blogs.discarded.find(params[:blog_id])

    Current.user.with_lock do
      if Current.user.blogs.count >= Current.user.blog_limit
        redirect_to app_blogs_trash_path, alert: "You can't restore this blog because you've already reached your blog limit"
      else
        blog.undiscard!
        redirect_to app_blogs_trash_path, notice: "#{blog.display_name} was successfully restored"
      end
    end
  end
end
