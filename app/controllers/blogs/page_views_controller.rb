class Blogs::PageViewsController < Blogs::BaseController
  skip_forgery_protection
  rate_limit to: 30, within: 1.minute, only: :create

  def create
    return head :no_content if from_the_app?
    return head :no_content if params[:path].to_s.start_with?("/previews/")
    return head :no_content if PageView.bot_user_agent?(request.user_agent)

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

  private

    # Links from the app and admin to a blog carry ref=app.
    def from_the_app?
      params[:path].to_s.match?(/[?&]ref=app\b/) && Referrer.new(params[:referrer]).domain == Rails.application.config.x.domain
    end
end
