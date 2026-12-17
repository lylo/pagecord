require "test_helper"

class App::Settings::SocialAccountsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    users(:joel).update!(features: [ "sharing" ])
    users(:vivian).update!(features: [ "sharing" ])
  end

  test "create connects nothing without the sharing feature" do
    users(:joel).update!(features: [])
    login_as users(:joel)

    assert_no_difference "Blog::SocialAccount.count" do
      post app_settings_social_accounts_path, params: { social_account: { platform: "bluesky", handle: "joel.bsky.social", secret: "abcd" } }
    end

    assert_redirected_to app_settings_audience_path
  end

  test "create connects an account Bluesky accepts" do
    login_as users(:joel)
    Bluesky.any_instance.stubs(:verify).returns(true)

    assert_difference "blogs(:joel).social_accounts.count" do
      post app_settings_social_accounts_path, params: { social_account: { platform: "bluesky", handle: "joel.bsky.social", secret: "abcd" } }
    end

    assert_redirected_to app_settings_audience_path
    follow_redirect!
    assert_select "turbo-frame#bluesky_account", text: /Connected as @joel.bsky.social/
  end

  test "create reports credentials Bluesky refuses" do
    login_as users(:joel)
    Bluesky.any_instance.stubs(:verify).raises(Bluesky::Error, "Bluesky didn't accept that handle and app password.")

    assert_no_difference "Blog::SocialAccount.count" do
      post app_settings_social_accounts_path, params: { social_account: { platform: "bluesky", handle: "joel.bsky.social", secret: "wrong" } }
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame#bluesky_account [role=alert]", text: "Bluesky didn't accept that handle and app password."
  end

  test "create needs a subscription" do
    login_as users(:vivian)

    assert_no_difference "Blog::SocialAccount.count" do
      post app_settings_social_accounts_path, params: { social_account: { platform: "bluesky", handle: "vivian.bsky.social", secret: "abcd" } }
    end

    assert_redirected_to app_settings_audience_path
  end

  test "destroy disconnects the account" do
    login_as users(:joel)
    Bluesky.any_instance.stubs(:verify).returns(true)
    account = blogs(:joel).social_accounts.create!(platform: :bluesky, handle: "joel.bsky.social", secret: "abcd")

    assert_difference "Blog::SocialAccount.count", -1 do
      delete app_settings_social_account_path(account)
    end
  end

  test "the audience page shows the connect form" do
    login_as users(:joel)

    get app_settings_audience_path

    assert_select "form[action='#{app_settings_social_accounts_path}'] input[name='social_account[handle]']"
  end
end
