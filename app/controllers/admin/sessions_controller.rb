class Admin::SessionsController < Admin::BaseController
  layout "app"

  skip_before_action :require_admin_session

  def new
  end

  def create
    if Current.user.authenticate_passkey(params.expect(:credential), challenge: Passkey::Challenge.new(session).take)
      AdminSession.new(session).start
      redirect_to url_from(params[:return_to]) || admin_users_path
    else
      redirect_to new_admin_session_path(return_to: url_from(params[:return_to])), alert: "That passkey didn't work. Please try again."
    end
  end
end
