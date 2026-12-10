class Blogs::EmailSubscribers::UnsubscribesController < Blogs::BaseController
  before_action :load_subscriber
  before_action :redirect_to_blog_host, except: :one_click
  before_action :set_locale
  skip_before_action :load_blog, :validate_user, :enforce_custom_domain, :require_blog_access
  skip_forgery_protection only: [ :one_click ]

  rate_limit to: 20, within: 1.minute, except: :one_click

  def show
  end

  def create
    @subscriber.destroy!
    render :show
  end

  def one_click
    @subscriber.destroy!
    head :ok
  end

  private

    def load_subscriber
      if @subscriber = EmailSubscriber.find_by(token: params[:token])
        @blog = @subscriber.blog
        Current.blog = @blog
        @user = @blog.user
      else
        redirect_to root_path, alert: I18n.t("email_subscribers.unsubscribes.not_found") and return
      end
    end
end
