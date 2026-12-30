require "test_helper"

class Admin::PasskeysControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest, PasskeyTest

  setup do
    @user = users(:joel)
    login_as @user
  end

  test "adds a passkey with a link from the console, once" do
    token = @user.generate_token_for(:passkey_enrolment)

    get new_admin_passkey_path(token:)
    assert_select "form[action='#{admin_passkeys_path}'] input[name='token'][value='#{token}']"

    assert_difference -> { @user.passkeys.count }, 1 do
      post admin_passkeys_path, params: { token:, credential: new_credential }
    end
    assert_redirected_to new_admin_session_path

    assert_link_refused token
  end

  test "can't add a passkey without a link" do
    assert_link_refused nil
  end

  test "an open admin still needs a link to add a passkey" do
    open_admin_as @user

    assert_link_refused nil

    assert_difference -> { @user.passkeys.count }, 1 do
      post admin_passkeys_path, params: { token: @user.generate_token_for(:passkey_enrolment), credential: new_credential }
    end
  end

  test "a link expires after an hour" do
    token = @user.generate_token_for(:passkey_enrolment)

    travel 61.minutes

    assert_link_refused token
  end

  test "a link only works for the account it was made for" do
    users(:vivian).update!(admin: true)

    assert_link_refused users(:vivian).generate_token_for(:passkey_enrolment)
  end

  test "people who aren't admins can't add a passkey" do
    login_as users(:vivian)
    token = users(:vivian).generate_token_for(:passkey_enrolment)

    get new_admin_passkey_path(token:)
    assert_redirected_to root_path

    assert_no_difference -> { Passkey.count } do
      post admin_passkeys_path, params: { token:, credential: "{}" }
    end
    assert_redirected_to root_path
  end

  test "refuses a passkey made on a blog's subdomain" do
    credential = FakePasskey.new.create(challenge: passkey_challenge, origin: "http://blog.example.com")

    assert_no_difference -> { Passkey.count } do
      post admin_passkeys_path, params: { token: @user.generate_token_for(:passkey_enrolment), credential: }
    end

    assert_equal "That passkey couldn't be added. Please try again.", flash[:alert]
  end

  test "refuses a passkey that is already added" do
    add_passkey_to @user

    assert_no_difference -> { Passkey.count } do
      post admin_passkeys_path, params: { token: @user.generate_token_for(:passkey_enrolment), credential: fake_passkey.create(challenge: passkey_challenge) }
    end

    assert_equal "That passkey couldn't be added. Please try again.", flash[:alert]
  end

  test "refuses a reply that isn't JSON" do
    token = @user.generate_token_for(:passkey_enrolment)

    assert_no_difference -> { Passkey.count } do
      post admin_passkeys_path, params: { token:, credential: "not json" }
    end

    assert_redirected_to new_admin_passkey_path(token:)
  end

  test "refuses a link that isn't text" do
    get new_admin_passkey_path(token: [ "list" ])

    assert_redirected_to new_admin_session_path
  end

  test "the button waits for the page's JavaScript" do
    get new_admin_passkey_path(token: @user.generate_token_for(:passkey_enrolment))

    assert_select "form[action='#{admin_passkeys_path}'] button[disabled][data-passkey-target='button']"
  end

  test "refuses a challenge older than five minutes" do
    credential = new_credential

    travel 6.minutes

    assert_no_difference -> { Passkey.count } do
      post admin_passkeys_path, params: { token: @user.generate_token_for(:passkey_enrolment), credential: }
    end
  end

  private

    def new_credential
      FakePasskey.new.create(challenge: passkey_challenge)
    end

    def assert_link_refused(token)
      get new_admin_passkey_path(token:)
      assert_redirected_to new_admin_session_path

      assert_no_difference -> { Passkey.count } do
        post admin_passkeys_path, params: { token:, credential: new_credential }
      end
      assert_redirected_to new_admin_session_path
    end
end
