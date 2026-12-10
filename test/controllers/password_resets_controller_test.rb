require "test_helper"

class PasswordResetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:joel)
  end

  test "new shows password reset form" do
    get new_password_reset_url
    assert_response :success
    assert_select "input[name='user[subdomain]']"
    assert_select "input[name='user[email]']"
  end

  test "create sends reset email and redirects" do
    assert_emails 1 do
      post password_resets_url, params: {
        user: { subdomain: @user.blog.subdomain, email: @user.email },
        rendered_at: signed_rendered_at
      }
    end

    assert_redirected_to password_resets_thanks_path
  end

  test "create does not reveal if user exists" do
    assert_emails 0 do
      post password_resets_url, params: {
        user: { subdomain: "nonexistent", email: "nobody@example.com" },
        rendered_at: signed_rendered_at
      }
    end

    assert_redirected_to password_resets_thanks_path
  end

  test "edit shows password form with valid token" do
    access_request = @user.access_requests.create!(purpose: "password_reset")

    get edit_password_reset_url(access_request.token)
    assert_response :success
  end

  test "edit rejects invalid token" do
    get edit_password_reset_url("invalid-token")
    assert_redirected_to login_path
  end

  test "edit rejects login token" do
    access_request = @user.access_requests.create!(purpose: "login")

    get edit_password_reset_url(access_request.token)
    assert_redirected_to login_path
  end

  test "edit rejects a discarded user" do
    access_request = @user.access_requests.create!(purpose: "password_reset")
    @user.discard!

    get edit_password_reset_url(access_request.token)
    assert_redirected_to sessions_closed_path
  end

  test "update sets password and signs in" do
    access_request = @user.access_requests.create!(purpose: "password_reset")

    patch password_reset_url(access_request.token), params: {
      user: { password: "newpass123456", password_confirmation: "newpass123456" }
    }

    assert_redirected_to app_root_path
    assert @user.reload.authenticate("newpass123456")
  end

  test "update removes the user's login links" do
    @user.access_requests.create!(accepted_at: 1.minute.ago)
    access_request = @user.access_requests.create!(purpose: "password_reset")

    patch password_reset_url(access_request.token), params: {
      user: { password: "newpass123456", password_confirmation: "newpass123456" }
    }

    assert_empty @user.access_requests.reload
  end

  test "a password reset signs out a session started before it" do
    get access_request_verification_url(@user.access_requests.create!.token)
    get app_posts_url
    assert_response :success

    @user.update!(password: "newpass123456")
    get app_posts_url

    assert_redirected_to login_path
  end

  test "the browser that resets the password stays signed in" do
    access_request = @user.access_requests.create!(purpose: "password_reset")

    patch password_reset_url(access_request.token), params: {
      user: { password: "newpass123456", password_confirmation: "newpass123456" }
    }
    get app_posts_url

    assert_response :success
  end

  test "update rejects expired token" do
    access_request = @user.access_requests.create!(purpose: "password_reset")
    access_request.update!(expires_at: 2.days.ago)

    patch password_reset_url(access_request.token), params: {
      user: { password: "newpass123456", password_confirmation: "newpass123456" }
    }

    assert_redirected_to login_path
  end
end
