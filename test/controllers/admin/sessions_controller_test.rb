require "test_helper"

class Admin::SessionsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest, PasskeyTest

  setup do
    @user = users(:joel)
    login_as @user
  end

  test "admin asks for a passkey and returns to the page that was wanted" do
    add_passkey_to @user

    get admin_users_path(search: "vivian")
    assert_redirected_to new_admin_session_path(return_to: "/admin/users?search=vivian")

    follow_redirect!
    assert_select "form[action='#{admin_session_path}'] input[name='return_to'][value='/admin/users?search=vivian']"
    assert_select "button[disabled][data-passkey-target='button']", "Use my passkey"

    open_admin_as @user, return_to: "/admin/users?search=vivian"
    assert_redirected_to "/admin/users?search=vivian"

    follow_redirect!
    assert_response :success
  end

  test "a locked admin can't change anything" do
    assert_no_changes -> { users(:vivian).reload.features } do
      patch admin_user_path(users(:vivian)), params: { user: { features: [ "custom_feature" ] } }
    end

    assert_redirected_to new_admin_session_path
  end

  test "Sidekiq and PgHero need an open admin session" do
    get "/admin/sidekiq"
    assert_redirected_to "/admin/session/new?return_to=/admin/sidekiq"
    assert_response :found
    get "/admin/pghero"
    assert_redirected_to "/admin/session/new?return_to=/admin/pghero"
    get "/admin/sidekiq/queues"
    assert_redirected_to "/admin/session/new?return_to=/admin/sidekiq"

    assert_not AdminConstraint.new.matches?(request)

    open_admin_as @user
    assert AdminConstraint.new.matches?(request)
  end

  test "an admin session ends after 12 hours" do
    open_admin_as @user

    travel 11.hours + 59.minutes
    get admin_users_path
    assert_response :success

    travel 2.minutes
    get admin_users_path
    assert_redirected_to new_admin_session_path(return_to: admin_users_path)
  end

  test "logging out closes admin" do
    open_admin_as @user
    logout
    login_as @user

    get admin_users_path

    assert_redirected_to new_admin_session_path(return_to: admin_users_path)
  end

  test "refuses a passkey used on a blog's subdomain" do
    add_passkey_to @user

    post admin_session_path, params: { credential: fake_passkey.get(challenge: passkey_challenge, origin: "http://blog.example.com") }

    assert_admin_refused
  end

  test "refuses a passkey without a fingerprint, face or PIN check" do
    add_passkey_to @user

    post admin_session_path, params: { credential: fake_passkey.get(challenge: passkey_challenge, user_verified: false) }

    assert_admin_refused
  end

  test "refuses a challenge that has been used" do
    add_passkey_to @user
    credential = fake_passkey.get(challenge: passkey_challenge)

    post admin_session_path, params: { credential: }
    assert_redirected_to admin_users_path

    post admin_session_path, params: { credential: }
    assert_equal "That passkey didn't work. Please try again.", flash[:alert]
  end

  test "refuses a challenge older than five minutes" do
    add_passkey_to @user
    credential = fake_passkey.get(challenge: passkey_challenge)

    travel 6.minutes
    post admin_session_path, params: { credential: }

    assert_admin_refused
  end

  test "refuses someone else's passkey" do
    add_passkey_to users(:vivian)
    add_passkey_to @user, passkey: FakePasskey.new

    post admin_session_path, params: { credential: fake_passkey.get(challenge: passkey_challenge) }

    assert_admin_refused
  end

  test "refuses a reply that isn't JSON, or whose id holds a null character" do
    add_passkey_to @user

    [ "not json", { id: "AA\u0000" }.to_json ].each do |credential|
      post admin_session_path, params: { credential: }

      assert_admin_refused
    end
  end

  test "remembers how many times a passkey says it has been used" do
    add_passkey_to @user

    post admin_session_path, params: { credential: fake_passkey.get(challenge: passkey_challenge, sign_count: 5) }
    assert_redirected_to admin_users_path
    assert_equal 5, @user.passkeys.sole.sign_count

    post admin_session_path, params: { credential: fake_passkey.get(challenge: passkey_challenge, sign_count: 5) }
    assert_equal "That passkey didn't work. Please try again.", flash[:alert]
  end

  test "a refused passkey keeps only a return address on this site" do
    post admin_session_path, params: { credential: "not json", return_to: { nested: "value" } }
    assert_redirected_to new_admin_session_path

    post admin_session_path, params: { credential: "not json", return_to: "/admin/users?search=vivian" }
    assert_redirected_to new_admin_session_path(return_to: "/admin/users?search=vivian")
  end

  test "doesn't return to another site" do
    open_admin_as @user, return_to: "https://evil.example.org/admin"

    assert_redirected_to admin_users_path
  end

  test "people who aren't admins are sent home" do
    login_as users(:vivian)

    get new_admin_session_path
    assert_redirected_to root_path
    post admin_passkey_challenge_path
    assert_redirected_to root_path
    post admin_session_path, params: { credential: "{}" }
    assert_redirected_to root_path
  end

  private

    def assert_admin_refused
      assert_equal "That passkey didn't work. Please try again.", flash[:alert]

      get admin_users_path
      assert_redirected_to new_admin_session_path(return_to: admin_users_path)
    end
end
