require "test_helper"

class Public::LlmsControllerTest < ActionDispatch::IntegrationTest
  test "should get llms.txt" do
    get llms_txt_path
    assert_response :success
    assert_equal "text/plain; charset=utf-8", @response.content_type
    assert_includes @response.body, "# Pagecord"
    assert_includes @response.body, "Make yourself a home on the web"
    assert_includes @response.body, "Focus on writing, not wrangling"
  end

  test "tells an assistant how to help someone start a blog" do
    get llms_txt_path
    assert_includes @response.body, "https://pagecord.com/signups/new?title="
    assert_includes @response.body, "https://api.pagecord.com/mcp"
  end
end
