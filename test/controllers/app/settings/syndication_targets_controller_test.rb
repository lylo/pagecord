require "test_helper"

class App::Settings::SyndicationTargetsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest
  include BlueskyStubs

  setup do
    users(:joel).update!(features: [ "syndication" ])
    users(:vivian).update!(features: [ "syndication" ])
    login_as users(:joel)
  end

  test "create connects an account Bluesky accepts" do
    stub_bluesky_account

    assert_difference "blogs(:joel).syndication_targets.count" do
      post app_settings_syndication_targets_path, params: { syndication_target: { service: "bluesky", handle: "joel.bsky.social", secret: APP_PASSWORD } }
    end

    assert_redirected_to app_settings_audience_path
    follow_redirect!
    assert_select "turbo-frame#bluesky_syndication_target", text: /Connected as @joel.bsky.social/
  end

  test "create reports credentials Bluesky refuses" do
    Bluesky.any_instance.stubs(:session).raises(Bluesky::Unauthorized)

    assert_no_difference "Blog::SyndicationTarget.count" do
      post app_settings_syndication_targets_path, params: { syndication_target: { service: "bluesky", handle: "joel.bsky.social", secret: APP_PASSWORD } }
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame#bluesky_syndication_target [role=alert]", text: /Bluesky didn't accept that handle and app password/
  end

  test "create refuses a service it doesn't know" do
    assert_no_difference "Blog::SyndicationTarget.count" do
      post app_settings_syndication_targets_path, params: { syndication_target: { service: "mastodon", handle: "joel.bsky.social", secret: APP_PASSWORD } }
    end

    assert_response :unprocessable_entity
  end

  test "create refuses a request that names no service" do
    post app_settings_syndication_targets_path, params: { syndication_target: { handle: "joel.bsky.social", secret: APP_PASSWORD } }

    assert_response :unprocessable_entity
  end

  test "create returns to Audience when the account is already connected" do
    connect_bluesky(blogs(:joel))

    assert_no_difference "Blog::SyndicationTarget.count" do
      post app_settings_syndication_targets_path, params: { syndication_target: { service: "bluesky", handle: "joel.bsky.social", secret: APP_PASSWORD } }
    end

    assert_redirected_to app_settings_audience_path
  end

  test "create connects nothing without the syndication feature" do
    users(:joel).update!(features: [])

    assert_no_difference "Blog::SyndicationTarget.count" do
      post app_settings_syndication_targets_path, params: { syndication_target: { service: "bluesky", handle: "joel.bsky.social", secret: APP_PASSWORD } }
    end

    assert_redirected_to app_settings_audience_path
  end

  test "create needs a subscription" do
    login_as users(:vivian)

    assert_no_difference "Blog::SyndicationTarget.count" do
      post app_settings_syndication_targets_path, params: { syndication_target: { service: "bluesky", handle: "vivian.bsky.social", secret: APP_PASSWORD } }
    end

    assert_redirected_to app_settings_audience_path
  end

  test "update switches between automatic and manual sharing" do
    account = connect_bluesky(blogs(:joel))

    patch app_settings_syndication_target_path(account), params: { syndication_target: { automatic: false } }

    assert_redirected_to app_settings_audience_path
    assert_not account.reload.automatic?
    follow_redirect!
    assert_select "turbo-frame#bluesky_syndication_target input[name='syndication_target[automatic]'][value=false][checked]"
  end

  test "update can't reach another blog's account" do
    account = connect_bluesky(blogs(:joel))
    login_as users(:vivian)

    patch app_settings_syndication_target_path(account), params: { syndication_target: { automatic: false } }

    assert_response :not_found
    assert account.reload.automatic?
  end

  test "create asks for the details again when Bluesky refuses them for any reason" do
    Bluesky.any_instance.stubs(:session).raises(Bluesky::Refused, "Bluesky didn't accept this post.")

    post app_settings_syndication_targets_path, params: { syndication_target: { service: "bluesky", handle: "joel.bsky.social", secret: APP_PASSWORD } }

    assert_select "turbo-frame#bluesky_syndication_target [role=alert]", text: /Bluesky didn't accept that handle and app password/
  end

  test "the audience page says when Bluesky has stopped accepting the app password" do
    connect_bluesky(blogs(:joel)).update_column(:unauthorized_at, Time.current)

    get app_settings_audience_path

    assert_select "turbo-frame#bluesky_syndication_target p.text-danger", text: /no longer accepts this app password/
  end

  test "destroy still disconnects once the syndication feature is off" do
    account = connect_bluesky(blogs(:joel))
    users(:joel).update!(features: [])

    assert_difference "Blog::SyndicationTarget.count", -1 do
      delete app_settings_syndication_target_path(account)
    end
  end

  test "the audience page keeps the Disconnect button once the syndication feature is off" do
    connect_bluesky(blogs(:joel))
    users(:joel).update!(features: [])

    get app_settings_audience_path

    assert_select "turbo-frame#bluesky_syndication_target button", text: "Disconnect"
    assert_select "turbo-frame#bluesky_syndication_target input[name='syndication_target[automatic]']", count: 0
  end

  test "destroy disconnects the account" do
    account = connect_bluesky(blogs(:joel))

    assert_difference "Blog::SyndicationTarget.count", -1 do
      delete app_settings_syndication_target_path(account)
    end
  end

  test "destroy can't reach another blog's account" do
    account = connect_bluesky(blogs(:joel))
    login_as users(:vivian)

    delete app_settings_syndication_target_path(account)

    assert_response :not_found
    assert Blog::SyndicationTarget.exists?(account.id)
  end

  test "the audience page shows the connect form" do
    get app_settings_audience_path

    assert_select "form[action='#{app_settings_syndication_targets_path}'] input[name='syndication_target[handle]']"
  end

  test "the audience page says when a connected account is paused" do
    connect_bluesky(blogs(:joel))
    blogs(:joel).update!(password: "open sesame")

    get app_settings_audience_path

    assert_select "turbo-frame#bluesky_syndication_target", text: /Nothing is shared while your blog is password protected/
  end
end
