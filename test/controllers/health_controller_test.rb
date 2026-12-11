require "test_helper"

class HealthControllerTest < ActionDispatch::IntegrationTest
  test "the health check names the revision it is running" do
    Rails.application.stubs(:revision).returns("c7680db4")

    get rails_health_check_path

    assert_response :success
    assert_equal "c7680db4", response.headers["Revision"]
  end
end
