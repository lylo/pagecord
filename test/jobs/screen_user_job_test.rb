require "test_helper"

class ScreenUserJobTest < ActiveJob::TestCase
  setup do
    ENV["CLEANTALK_AUTH_KEY"] = "test-key"
  end

  teardown do
    ENV.delete("CLEANTALK_AUTH_KEY")
  end

  test "retries when CleanTalk is unavailable" do
    CleanTalk.stubs(:check_newuser).raises(CleanTalk::Unavailable)

    assert_enqueued_with(job: ScreenUserJob) do
      ScreenUserJob.perform_now(users(:joel).id, ip: "1.2.3.4", user_agent: "Mozilla/5.0")
    end
  end
end
