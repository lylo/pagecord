require "test_helper"

class App::Settings::EmailChangeRequests::VerificationsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:joel)
    login_as @user
  end

  test "should verify email change request and update user email" do
    request = @user.email_change_requests.create!(new_email: "new_email@example.com")

    get app_settings_email_change_requests_verification_path(request.token_digest)

    assert_redirected_to edit_app_settings_account_path
    assert_equal request.new_email, @user.reload.email
    assert_not_nil request.reload.accepted_at
  end

  test "the browser that confirms an email change stays signed in" do
    request = @user.email_change_requests.create!(new_email: "new_email@example.com")

    get app_settings_email_change_requests_verification_path(request.token_digest)
    get edit_app_settings_account_path

    assert_response :success
  end

  test "an email change signs out a session started before it" do
    @user.email_change_requests.create!(new_email: "new_email@example.com").accept!

    get edit_app_settings_account_path

    assert_redirected_to login_path
  end

  test "an email change cancels login links sent to the old address" do
    login_link = @user.access_requests.create!
    reset_link = @user.access_requests.create!(purpose: "password_reset")

    @user.email_change_requests.create!(new_email: "new_email@example.com").accept!

    assert_not AccessRequest.exists?(login_link.id)
    assert_not AccessRequest.exists?(reset_link.id)
  end

  test "logging in from the link finishes the email change" do
    request = @user.email_change_requests.create!(new_email: "new_email@example.com")
    logout

    get app_settings_email_change_requests_verification_path(request.token_digest)
    assert_redirected_to login_path
    assert_equal "Log in with your old email address to finish changing it", flash[:alert]
    assert_nil request.reload.accepted_at

    login_as @user
    assert_redirected_to app_settings_email_change_requests_verification_path(request.token_digest)

    follow_redirect!
    assert_equal "Your email has been changed", flash[:notice]
    assert_equal "new_email@example.com", @user.reload.email
  end

  test "another account can't confirm the email change" do
    request = users(:elliot).email_change_requests.create!(new_email: "new_email@example.com")

    get app_settings_email_change_requests_verification_path(request.token_digest)

    assert_redirected_to root_path
    assert_nil request.reload.accepted_at
    assert_not_equal "new_email@example.com", users(:elliot).reload.email
  end

  test "should not verify already accepted email change request" do
    request = @user.email_change_requests.create!(
      new_email: "new_email@example.com",
      accepted_at: Time.current
    )
    original_email = @user.email

    get app_settings_email_change_requests_verification_path(request.token_digest)

    assert_redirected_to root_path
    assert_equal original_email, @user.reload.email
  end

  test "should not verify expired email change request" do
    request = @user.email_change_requests.create!(new_email: "new_email@example.com", expires_at: 1.minute.ago)
    original_email = @user.email

    get app_settings_email_change_requests_verification_path(request.token_digest)

    assert_redirected_to root_path
    assert_equal original_email, @user.reload.email
    assert_nil request.reload.accepted_at
  end
end
