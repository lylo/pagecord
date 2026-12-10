require "test_helper"

class AccessRequests::VerificationsControllerTest < ActionDispatch::IntegrationTest
  test "should send welcome email when verifying access request" do
    user = users(:elliot)

    assert_emails 1 do
      get access_request_verification_url("elliot-token")
    end

    assert_redirected_to app_posts_url
    assert user.reload.verified
  end

  test "should record a Plausible event when verifying a new signup" do
    assert_enqueued_with(job: PlausibleEventJob, args: [ "Signup verified", { url: root_url, user_agent: "", ip: "127.0.0.1" } ]) do
      get access_request_verification_url("elliot-token")
    end
  end

  test "should not verify expired access request" do
    user = users(:elliot)

    get access_request_verification_url("elliot-expired-token")

    assert_redirected_to root_path
    assert_not user.reload.verified
  end

  test "should not verify access request with invalid token" do
    get access_request_verification_url("invalid")

    assert_redirected_to root_path
  end

  test "should re-verify access request with 5 minutes" do
    user = users(:joel)
    access_request = user.access_requests.create!(accepted_at: 1.minute.ago)
    get access_request_verification_url(access_request.token)

    assert_redirected_to app_posts_path
  end

  test "reopening a used link does not extend its 5 minutes" do
    access_request = users(:joel).access_requests.create!(accepted_at: 4.minutes.ago)

    assert_no_changes -> { access_request.reload.accepted_at } do
      get access_request_verification_url(access_request.token)
    end
  end

  test "should not re-verify access request after 5 minutes" do
    user = users(:joel)
    access_request = user.access_requests.create!(accepted_at: 6.minutes.ago)
    get access_request_verification_url(access_request.token)

    assert_redirected_to root_path
  end

  test "should not verify or subscribe a discarded user" do
    user = users(:elliot)
    user.discard!

    assert_no_enqueued_jobs(only: MarketingAutomation::AddContactJob) do
      get access_request_verification_url("elliot-token")
    end

    assert_redirected_to sessions_closed_path
    assert_not user.reload.verified
  end

  test "should reject password_reset token for login" do
    user = users(:joel)
    access_request = user.access_requests.create!(purpose: "password_reset")

    get access_request_verification_url(access_request.token)

    assert_redirected_to root_path
  end
end
