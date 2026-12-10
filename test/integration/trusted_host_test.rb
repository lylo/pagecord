require "test_helper"

class TrustedHostTest < ActionDispatch::IntegrationTest
  test "a forwarded host does not choose the blog" do
    host! "example.com"
    get "/login", headers: { "X-Forwarded-Host" => "#{blogs(:joel).subdomain}.example.com" }

    assert_response :success
    assert_select "form[action=?]", sessions_path
  end

  test "a forwarded host does not set the trailing slash redirect" do
    host! "example.com"
    get "/login/", headers: { "X-Forwarded-Host" => "evil.example" }

    assert_redirected_to "http://example.com/login"
  end

  test "a port in the host header stays out of blog links behind the proxy" do
    blog = blogs(:joel)
    host! "#{blog.host}:1"
    get "/", headers: { "X-Forwarded-Proto" => "https" }

    assert_response :success
    assert_no_match "#{blog.host}:1", response.body
  end
end
