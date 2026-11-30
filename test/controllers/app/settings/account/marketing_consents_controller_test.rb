require "test_helper"

class App::Settings::Account::MarketingConsentsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:vivian)
    login_as @user
  end

  test "create gives consent" do
    post app_settings_account_marketing_consent_path

    assert_redirected_to edit_app_settings_account_path
    assert @user.reload.marketing_consent?
  end

  test "destroy withdraws consent" do
    @user.update!(marketing_consent: true)

    delete app_settings_account_marketing_consent_path

    assert_redirected_to edit_app_settings_account_path
    assert_not @user.reload.marketing_consent?
  end
end
