class App::Settings::Account::MarketingConsentsController < App::BaseController
  def create
    Current.user.update!(marketing_consent: true)
    redirect_to edit_app_settings_account_path, notice: "You're subscribed to the Pagecord newsletter and tips"
  end

  def destroy
    Current.user.update!(marketing_consent: false)
    redirect_to edit_app_settings_account_path, notice: "You're unsubscribed from the Pagecord newsletter and tips"
  end
end
