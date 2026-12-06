module AnnualScoped
  extend ActiveSupport::Concern

  included do
    before_action :require_annual_feature, :set_annual
  end

  private

    def require_annual_feature
      redirect_to app_root_path unless current_features.enabled?(:annual)
    end

    def set_annual
      @annual = @blog.annuals.find_by!(year: params[:annual_year] || params[:year])
    end
end
