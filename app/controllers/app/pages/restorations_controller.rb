class App::Pages::RestorationsController < App::BaseController
  def create
    page = @blog.pages.discarded.find_by!(token: params[:page_token])
    page.undiscard!

    if (missing = page.missing_snippet_names.compact_blank).any?
      redirect_to app_pages_trash_path, alert: "Page restored, but it uses a snippet that no longer exists: #{missing.to_sentence}"
    else
      redirect_to app_pages_trash_path, notice: "Page was successfully restored"
    end
  end
end
