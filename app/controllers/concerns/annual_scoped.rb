module AnnualScoped
  extend ActiveSupport::Concern

  included do
    before_action :set_annual
  end

  private

    def set_annual
      @annual = @blog.annuals.find_by!(year: params[:annual_year] || params[:year])
    end
end
