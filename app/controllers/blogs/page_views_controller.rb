class Blogs::PageViewsController < Blogs::BaseController
  skip_forgery_protection
  rate_limit to: 30, within: 1.minute, only: :create

  MAX_URL_LENGTH = 2048

  def create
    return head :no_content if params[:path].to_s.start_with?("/previews/")
    return head :no_content if PageView.bot_user_agent?(request.user_agent)
    return head :no_content if params.values_at(:path, :referrer).any? { it.to_s.length > MAX_URL_LENGTH }

    TrackPageViewJob.perform_later(
      @blog.id,
      params[:post_token],
      request.ip,
      request.user_agent,
      params[:path],
      params[:referrer],
      request.headers["CF-IPCountry"]
    )

    head :no_content
  end
end
