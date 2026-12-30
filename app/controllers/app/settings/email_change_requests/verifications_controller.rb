class App::Settings::EmailChangeRequests::VerificationsController < App::BaseController
  def show
    if email_change_request = Current.user.email_change_requests.active.pending.find_by(token_digest: params[:token])
      email_change_request.accept!
      session[:credentials] = Current.user.reload.credentials_fingerprint

      redirect_to edit_app_settings_account_path, notice: "Your email has been changed"
    else
      redirect_to root_path, alert: "This link has expired, or belongs to a different account"
    end
  end

  private

    def require_login
      return if Current.user

      session[:return_to] = request.fullpath
      redirect_to login_path, alert: "Log in with your old email address to finish changing it"
    end
end
