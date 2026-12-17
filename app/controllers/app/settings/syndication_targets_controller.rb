class App::Settings::SyndicationTargetsController < App::BaseController
  before_action :require_syndication, except: :destroy
  before_action :require_subscription, only: :create

  rescue_from ActiveRecord::RecordNotUnique, with: -> { redirect_to app_settings_audience_path }
  rescue_from ActiveRecord::SubclassNotFound, with: -> { head :unprocessable_entity }

  def create
    target = Blog::SyndicationTarget.sti_class_for(target_params[:service]).new(target_params.merge(blog: @blog))

    if target.save || target.errors.of_kind?(:service, :taken)
      redirect_to app_settings_audience_path
    else
      render partial: "app/settings/syndication_targets/#{target.service}", locals: { target: target }, status: :unprocessable_entity
    end
  end

  def update
    @blog.syndication_targets.find(params[:id]).update!(params.expect(syndication_target: [ :automatic ]))

    redirect_to app_settings_audience_path
  end

  def destroy
    @blog.syndication_targets.find(params[:id]).destroy!

    redirect_to app_settings_audience_path
  end

  private
    def require_syndication
      redirect_to app_settings_audience_path unless current_features.enabled?(:syndication)
    end

    def require_subscription
      redirect_to app_settings_audience_path, alert: "Subscribe to share your posts." unless Current.user.subscribed?
    end

    def target_params
      params.expect(syndication_target: [ :service, :handle, :secret ])
    end
end
