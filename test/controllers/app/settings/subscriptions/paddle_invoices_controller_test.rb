require "test_helper"
require "mocha/minitest"

class App::Settings::Subscriptions::PaddleInvoicesControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:joel)
    @user.subscription.update!(paddle_customer_id: "ctm_joel")
    login_as @user
  end

  test "opens the portal for the user's own customer" do
    api = mock
    api.expects(:create_customer_portal_session)
      .with("ctm_joel", [ @user.subscription.paddle_subscription_id ])
      .returns({ "data" => { "urls" => { "general" => { "overview" => "https://customer-portal.paddle.com/cpl_1" } } } })
    PaddleApi.stubs(:new).returns(api)

    get app_settings_paddle_invoices_path

    assert_redirected_to "https://customer-portal.paddle.com/cpl_1"
  end

  test "refuses the portal when another user's subscription has the same customer" do
    subscriptions(:two).update!(paddle_customer_id: "ctm_joel")
    PaddleApi.expects(:new).never

    get app_settings_paddle_invoices_path

    assert_redirected_to app_settings_subscriptions_path
    assert_match "hello@pagecord.com", flash[:alert]
  end
end
