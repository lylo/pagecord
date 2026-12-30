require "test_helper"
require "mocha/minitest"

class OpenGraphHelperTest < ActionView::TestCase
  include OpenGraphHelper

  test "open_graph_image uses custom open_graph_image attachment when present" do
    @post = posts(:one)

    og_image = mock("og_image")
    og_image.stubs(:attached?).returns(true)
    @post.stubs(:open_graph_image).returns(og_image)

    stubs(:resized_image_url).with(og_image, width: 1200, height: 630, crop: true).returns("https://example.com/custom-og.jpg")

    assert_equal "https://example.com/custom-og.jpg", open_graph_image
  end

  test "open_graph_image falls back to first_image when no custom image attached" do
    @post = posts(:one)

    not_attached = mock("not_attached")
    not_attached.stubs(:attached?).returns(false)
    @post.stubs(:open_graph_image).returns(not_attached)

    content_image = mock("content_image")
    @post.stubs(:first_image).returns(content_image)

    stubs(:resized_image_url).with(content_image, width: 1200, height: 630, crop: true).returns("https://example.com/first-image.jpg")

    assert_equal "https://example.com/first-image.jpg", open_graph_image
  end

  test "open_graph_image returns dynamic image when suppressed, even with first image present" do
    with_og_env_vars do
      @post = posts(:one)
      @post.open_graph_image_suppressed = true

      attachment = mock("attachment")
      @post.stubs(:first_image).returns(attachment)

      result = open_graph_image

      assert_includes result, "https://og.example.com/og"
      assert_includes result, "The+Art+of+Street+Photography"
    end
  end

  test "open_graph_image returns dynamic image when suppressed, even with custom image attached" do
    with_og_env_vars do
      @post = posts(:one)
      @post.open_graph_image_suppressed = true

      attached = mock("attached")
      attached.stubs(:attached?).returns(true)
      @post.stubs(:open_graph_image).returns(attached)

      result = open_graph_image

      assert_includes result, "https://og.example.com/og"
    end
  end

  test "text-only post for subscribed account should have custom open graph image" do
    with_og_env_vars do
      @post = posts(:one)

      assert_equal "https://og.example.com/og?accentColor=%234fbd9c&avatar=http%3A%2F%2Ftest.host%2Fpagecord-mark-96.png&bgColor=%23ffffff&blogTitle=%40joel&font=sans&lang=en&textColor=%23334155&title=The+Art+of+Street+Photography", open_graph_image
    end
  end

  test "dynamic open graph image uses the blog's font" do
    with_og_env_vars do
      @post = posts(:one)
      @post.blog.font = "serif"

      assert_includes open_graph_image, "&font=serif&"
    end
  end

  test "dynamic open graph image has the post's language" do
    with_og_env_vars do
      @post = posts(:one)
      @post.locale = "ja"

      assert_includes open_graph_image, "&lang=ja&"
    end
  end

  test "dynamic open graph image signs every parameter" do
    with_og_env_vars do
      ENV["OG_SIGNING_SECRET"] = "secret"
      @post = posts(:one)

      params = Rack::Utils.parse_query(URI(open_graph_image).query)
      signature = params.delete("signature")

      assert_equal OpenSSL::HMAC.hexdigest("SHA256", "secret", JSON.generate(params.sort)), signature
    ensure
      ENV["OG_SIGNING_SECRET"] = nil
    end
  end

  test "an untitled post's open graph image shows up to 140 characters of its text" do
    with_og_env_vars do
      @post = blogs(:joel).posts.create!(content: "<p>#{"The tide was out this morning. " * 6}</p>")
      title = Rack::Utils.parse_query(URI(open_graph_image).query)["title"]

      assert_equal @post.summary(limit: 140), title
      assert_operator title.length, :>, @post.display_title.length
    end
  end

  test "a titled post's open graph image shows its title" do
    with_og_env_vars do
      @post = blogs(:joel).posts.create!(title: "Low tide", content: "<p>#{"The tide was out this morning. " * 6}</p>")

      assert_equal "Low tide", Rack::Utils.parse_query(URI(open_graph_image).query)["title"]
    end
  end

  test "a note's open graph image shows its text" do
    with_og_env_vars do
      @note = notes(:older)
      @blog = @note.blog

      params = Rack::Utils.parse_query(URI(open_graph_image).query)
      assert_equal @note.text, params["title"]
      assert_equal @blog.display_name, params["blogTitle"]
    end
  end

  test "a long note's open graph image shows all its words, without links" do
    with_og_env_vars do
      words = "Low tide this morning 🌊 #{"and nobody else about " * 9}".strip
      @note = blogs(:joel).notes.new(text: "#{words} https://example.com/tide.jpg")

      assert_equal words, Rack::Utils.parse_query(URI(open_graph_image).query)["title"]
    end
  end

  test "text-only post for free account has a dynamic open graph image" do
    with_og_env_vars do
      @post = posts(:three)

      assert_includes open_graph_image, "https://og.example.com/og"
    end
  end

  private

    def with_og_env_vars(&block)
      ENV["OG_WORKER_URL"] = "https://og.example.com/og"

      yield

      ENV["OG_WORKER_URL"] = nil
    end
end
