class App::Settings::SocialAccountsController < App::BaseController
  before_action :require_sharing, except: :destroy
  rescue_from ActiveRecord::RecordNotUnique, with: -> { redirect_to app_settings_audience_path }
  before_action :require_subscription, only: :create

  def create
    account = @blog.social_accounts.new(social_account_params)

    if account.save
      redirect_to app_settings_audience_path
    else
      render partial: "app/settings/social_accounts/bluesky", locals: { account: account }, status: :unprocessable_entity
    end
  end

  def update
    @blog.social_accounts.find(params[:id]).update!(params.expect(social_account: [ :automatic ]))

    redirect_to app_settings_audience_path
  end

  def destroy
    @blog.social_accounts.find(params[:id]).destroy!

    redirect_to app_settings_audience_path
  end

  private
    def require_sharing
      redirect_to app_settings_audience_path unless current_features.enabled?(:sharing)
    end

    def require_subscription
      redirect_to app_settings_audience_path, alert: "Subscribe to share your posts." unless Current.user.subscribed?
    end

    def social_account_params
      params.expect(social_account: [ :platform, :handle, :secret ])
    end
end
