require "application_system_test_case"

class AdminPasskeyTest < ApplicationSystemTestCase
  setup do
    @user = users(:joel)
    Passkey.stubs(domain: "localhost", origin: Capybara.app_host)

    visit access_request_verification_path(@user.access_requests.create!.token)
    @authenticator = page.driver.browser.add_virtual_authenticator(
      Selenium::WebDriver::VirtualAuthenticatorOptions.new(protocol: :ctap2, transport: :internal, resident_key: true, user_verification: true, user_verified: true)
    )
  end

  teardown { @authenticator.remove! if @authenticator&.valid? }

  test "adds a passkey and opens admin with it" do
    visit new_admin_passkey_path(token: @user.generate_token_for(:passkey_enrolment))
    click_button "Add a passkey"
    assert page.has_content?("Passkey added", wait: 5)

    @authenticator.user_verified = false
    click_button "Use my passkey"
    assert page.has_content?("No passkey came back from your browser", wait: 5)

    @authenticator.user_verified = true
    click_button "Use my passkey"
    assert_current_path admin_users_path, wait: 5
  end
end
