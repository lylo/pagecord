class App::Settings::Account::PasswordsController < App::BaseController
  def destroy
    Current.user.update!(password: nil)
    session[:credentials] = Current.user.credentials_fingerprint

    redirect_to edit_app_settings_account_path, notice: "Your password has been removed"
  end
end
