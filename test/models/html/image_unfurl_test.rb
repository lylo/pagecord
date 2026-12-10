require "test_helper"

class Html::ImageUnfurlTest < ActiveSupport::TestCase
  test "should unfurl image url from plain text" do
    unfurl = Html::ImageUnfurl.new
    html = unfurl.transform("https://example.com/image.jpg")
    assert_equal "<img src=\"https://example.com/image.jpg\" pagecord=\"true\">", html
  end

  test "should unfurl image url from HTML" do
    unfurl = Html::ImageUnfurl.new
    html = unfurl.transform("<div><a href=\"https://example.com/image.jpg\">https://example.com/image.jpg</a></div>")
    assert_equal "<div><img src=\"https://example.com/image.jpg\" pagecord=\"true\"></div>", html
  end

  test "should not unfurl a link that doesn't end in an image extension" do
    html = "<div><a href=\"https://example.com/image\">https://example.com/image</a></div>"

    assert_equal html, Html::ImageUnfurl.new.transform(html)
  end

  test "should not unfurl an image at an IP address or a local hostname" do
    %w[ http://127.0.0.1/image.jpg http://[::1]/image.jpg http://localhost/image.jpg http://intranet/image.jpg ].each do |url|
      assert_equal url, Html::ImageUnfurl.new.transform(url)
    end
  end

  test "should not unfurl URLs without a host" do
    unfurl = Html::ImageUnfurl.new
    html = unfurl.transform("check out http:// or https://")
    assert_equal "check out http:// or https://", html
  end
end
