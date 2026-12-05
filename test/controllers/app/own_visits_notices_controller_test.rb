require "test_helper"

class App::OwnVisitsNoticesControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    login_as users(:joel)
  end

  test "dismissing the notice removes it from the page" do
    delete app_own_visits_notice_path, as: :turbo_stream
    assert_match %(<turbo-stream action="remove" target="own_visits_notice">), response.body
  end

  test "a dismissed notice stays off the Analytics page" do
    delete app_own_visits_notice_path
    assert_redirected_to app_analytics_path

    get app_analytics_path
    assert_select "#own_visits_notice", count: 0
  end
end
