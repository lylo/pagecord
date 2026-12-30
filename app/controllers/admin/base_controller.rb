class Admin::BaseController < App::BaseController
  layout "admin"

  before_action :require_admin, :require_admin_session

  private

    def require_admin
      redirect_to root_path unless Current.user.admin?
    end

    def require_admin_session
      return if AdminSession.new(session).active?

      redirect_to new_admin_session_path(return_to: (request.fullpath if request.get? || request.head?))
    end
end
