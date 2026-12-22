require "test_helper"

class FilterParameterLoggingTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers

  setup { @token = SecureRandom.urlsafe_base64 }

  test "filters emailed tokens from the logged path" do
    assert_equal "/verify/[FILTERED]", logged_path(access_request_verification_path(@token))
    assert_equal "/verify/[FILTERED]?a=b", logged_path(access_request_verification_path(@token, a: "b"))
    assert_equal "/password_resets/[FILTERED]/edit", logged_path(edit_password_reset_path(@token))
    assert_equal "/app/settings/email_change_requests/verify/[FILTERED]", logged_path(app_settings_email_change_requests_verification_path(@token))
    assert_equal "/app/settings/sender_email_addresses/verify/[FILTERED]", logged_path(app_settings_sender_email_addresses_verification_path(@token))
  end

  test "leaves other paths alone" do
    assert_equal password_resets_thanks_path, logged_path(password_resets_thanks_path)
    assert_equal edit_app_post_path("abc123"), logged_path(edit_app_post_path("abc123"))
  end

  private

    def logged_path(url)
      ActionDispatch::Request.new(Rack::MockRequest.env_for(url)).filtered_path
    end
end
