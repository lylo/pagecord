class App::Settings::Account::MarketingConsentsController < App::BaseController
  def create
    Current.user.update!(marketing_consent: true)
    redirect_to edit_app_settings_account_path, notice: "You're subscribed to tips from Pagecord"
  end

  def destroy
    Current.user.update!(marketing_consent: false)
    redirect_to edit_app_settings_account_path, notice: "You're unsubscribed from Pagecord tips"
  end
end
