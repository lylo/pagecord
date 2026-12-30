require "test_helper"

class App::Settings::Account::PasswordsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:vivian)
    @user.update!(password: "correct horse battery")
    login_as @user
  end

  test "destroy removes the password and stays logged in" do
    delete app_settings_account_password_path

    assert_redirected_to edit_app_settings_account_path
    assert_not @user.reload.has_password?

    follow_redirect!
    assert_response :success
    assert_select "a[href=?]", new_password_reset_path, text: "set a password"
    assert_select "form[action=?]", app_settings_account_password_path, count: 0
  end

  test "destroy logs out other sessions" do
    other = open_session
    other.extend(AuthenticatedTest)
    other.host! host
    other.login_as @user
    other.get edit_app_settings_account_path
    other.assert_response :success

    delete app_settings_account_password_path

    other.get edit_app_settings_account_path
    other.assert_redirected_to login_path
  end

  test "destroy needs a login" do
    logout

    delete app_settings_account_password_path

    assert_redirected_to login_path
    assert @user.reload.has_password?
  end

  test "account settings offers to remove a password" do
    get edit_app_settings_account_path

    assert_select "form[action=?] button", app_settings_account_password_path, text: "Remove password"
  end
end
