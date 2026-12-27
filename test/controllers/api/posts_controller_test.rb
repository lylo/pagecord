require "test_helper"

class Api::PostsControllerTest < ActionDispatch::IntegrationTest
  setup do
    host! "api.example.com"

    @blog = blogs(:joel)
    @user = users(:joel)
    @user.update!(trial_ends_at: 30.days.from_now)

    @post = posts(:one)
    @draft = posts(:joel_draft)
  end

  # -- Authentication --

  test "returns unauthorized without token" do
    get "/posts"
    assert_response :unauthorized
  end

  test "returns unauthorized with invalid token" do
    get "/posts", headers: auth_header("bad-token")
    assert_response :unauthorized
  end

  test "returns unauthorized for discarded blog api key" do
    @blog.discard!

    get "/posts", headers: auth_header
    assert_response :unauthorized
  end

  test "returns forbidden without premium access" do
    @user.subscription.destroy!
    @user.update!(trial_ends_at: nil)
    get "/posts", headers: auth_header
    assert_response :forbidden
  end

  # -- Index --

  test "index returns published and released posts by default" do
    get "/posts", headers: auth_header

    assert_response :success
    posts = JSON.parse(response.body)
    statuses = posts.map { |p| p["status"] }
    assert statuses.all? { |s| s == "published" }, "Expected only published posts"
    assert posts.none? { |p| p["title"] == "Draft post" }
  end

  test "index with status=draft returns only drafts" do
    get "/posts", params: { status: "draft" }, headers: auth_header

    assert_response :success
    posts = JSON.parse(response.body)
    assert posts.all? { |p| p["status"] == "draft" }
    assert posts.any? { |p| p["title"] == "Draft post" }
  end

  test "index with status=published returns published posts" do
    get "/posts", params: { status: "published" }, headers: auth_header

    assert_response :success
    posts = JSON.parse(response.body)
    assert posts.all? { |p| p["status"] == "published" }
  end

  test "index with published_after filters posts" do
    published_after = 2.days.ago.beginning_of_day
    get "/posts", params: { published_after: published_after.iso8601 }, headers: auth_header

    assert_response :success
    posts = JSON.parse(response.body)
    assert posts.any?, "expected at least one post"
    posts.each do |p|
      assert Time.parse(p["published_at"]) >= published_after
    end
  end

  test "index with published_before filters posts" do
    published_before = 2.days.ago
    get "/posts", params: { published_before: published_before.iso8601 }, headers: auth_header

    assert_response :success
    posts = JSON.parse(response.body)
    posts.each do |p|
      assert Time.parse(p["published_at"]) <= published_before
    end
  end

  test "index with date range filters posts" do
    after_time = 5.days.ago.beginning_of_day
    before_time = Time.current.beginning_of_day

    get "/posts", params: {
      published_after: after_time.iso8601,
      published_before: before_time.iso8601
    }, headers: auth_header

    assert_response :success
    posts = JSON.parse(response.body)
    assert posts.any?, "Expected some posts in range"
    posts.each do |p|
      t = Time.parse(p["published_at"])
      assert t >= after_time, "Post published_at #{t} is before #{after_time}"
      assert t <= before_time, "Post published_at #{t} is after #{before_time}"
    end
  end

  test "index includes pagination headers" do
    get "/posts", headers: auth_header

    assert response.headers["X-Total-Count"].present?
    assert response.headers["link"].present?
  end

  test "index returns 400 for invalid published_after timestamp" do
    get "/posts", params: { published_after: "not-a-date" }, headers: auth_header
    assert_response :bad_request
  end

  test "index returns 400 for out-of-range page" do
    get "/posts", params: { page: 999 }, headers: auth_header
    assert_response :bad_request
  end

  # -- Show --

  test "show returns a post" do
    get "/posts/#{@post.token}", headers: auth_header

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @post.title, json["title"]
    assert_equal @post.token, json["token"]
  end

  test "show returns 404 for unknown token" do
    get "/posts/nonexistent", headers: auth_header
    assert_response :not_found
  end

  test "show does not return another blog's post" do
    other_post = posts(:three) # vivian's post
    get "/posts/#{other_post.token}", headers: auth_header
    assert_response :not_found
  end

  # -- Create --

  test "create makes a new published post" do
    assert_difference "Post.count" do
      post "/posts", params: {
        title: "New Post", content: "Hello world", slug: "new-post", status: "published"
      }, headers: auth_header
    end

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "New Post", json["title"]
    assert_equal "published", json["status"]
    assert_equal "http://joel.example.com/new-post", json["url"]
    assert json.key?("preview_url")
    assert_nil json["preview_url"]
  end

  test "create makes a link post" do
    post "/posts", params: {
      title: "Linked", content: "Hello", link_url: "https://example.com/article", status: "published"
    }, headers: auth_header

    assert_response :created
    assert_equal "https://example.com/article", JSON.parse(response.body)["link_url"]
  end

  test "create with tags" do
    post "/posts", params: {
      title: "Tagged", content: "Hello", tags: "ruby, rails", status: "published"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal %w[rails ruby], json["tag_list"]
  end

  test "create makes a draft post" do
    assert_difference "Post.count" do
      post "/posts", params: {
        title: "Draft", content: "WIP", status: "draft"
      }, headers: auth_header
    end

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "draft", json["status"]
    assert json.key?("url")
    assert_nil json["url"]

    get json["preview_url"]
    assert_response :success
    assert_select "article", text: /WIP/
  end

  test "create gives a scheduled post no url until it is released" do
    post "/posts", params: {
      title: "Later", content: "Soon", status: "published", published_at: 1.day.from_now.iso8601
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_nil json["url"]
    assert_match "http://joel.example.com/previews/", json["preview_url"]
  end

  test "create converts markdown to html when content_format is markdown" do
    post "/posts", params: {
      title: "Markdown Post", content: "Hello **world**", content_format: "markdown", status: "published"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_includes json["content"], "<strong>world</strong>"
  end

  test "create extracts front matter from markdown" do
    post "/posts", params: {
      content: "---\ntitle: From Front Matter\nslug: fm-slug\ntags:\n  - ruby\n  - rails\nstatus: published\n---\nHello **world**",
      content_format: "markdown"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "From Front Matter", json["title"]
    assert_equal "fm-slug", json["slug"]
    assert_includes json["tag_list"], "ruby"
    assert_includes json["tag_list"], "rails"
    assert_equal "published", json["status"]
    assert_includes json["content"], "<strong>world</strong>"
    assert_not_includes json["content"], "---"
    assert_not_includes json["content"], "front matter"
  end

  test "create prefers explicit params over front matter" do
    post "/posts", params: {
      title: "Explicit Title",
      content: "---\ntitle: FM Title\nstatus: published\n---\nBody",
      content_format: "markdown",
      status: "draft"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "Explicit Title", json["title"]
    assert_equal "draft", json["status"]
  end

  test "create handles front matter date field" do
    post "/posts", params: {
      content: "---\ntitle: Dated Post\ndate: '2024-06-15'\nstatus: published\n---\nBody",
      content_format: "markdown"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "2024-06-15", Time.parse(json["published_at"]).strftime("%Y-%m-%d")
  end

  test "create returns 422 with malformed front matter in markdown" do
    post "/posts", params: {
      title: "Broken FM",
      content: "---\ntitle: [invalid\nyaml: :\n---\nBody text",
      content_format: "markdown",
      status: "published"
    }, headers: auth_header

    assert_response :unprocessable_entity
    json = JSON.parse(response.body)
    assert_match /Invalid front matter/, json["error"]
  end

  test "create leaves html untouched without content_format" do
    post "/posts", params: {
      title: "HTML Post", content: "<p>Hello <strong>world</strong></p>", status: "published"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_includes json["content"], "<strong>world</strong>"
  end

  test "update converts markdown to html when content_format is markdown" do
    patch "/posts/#{@post.token}", params: {
      content: "Updated **content**", content_format: "markdown"
    }, headers: auth_header

    assert_response :success
    json = JSON.parse(response.body)
    assert_includes json["content"], "<strong>content</strong>"
  end

  test "create returns 400 for invalid status" do
    post "/posts", params: {
      title: "Bad Status", content: "Body", status: "bogus"
    }, headers: auth_header

    assert_response :bad_request
  end

  test "create returns 400 for invalid status from markdown front matter" do
    post "/posts", params: {
      content: "---\nstatus: bogus\n---\nBody",
      content_format: "markdown"
    }, headers: auth_header

    assert_response :bad_request
    assert_equal "'bogus' is not a valid status", JSON.parse(response.body)["error"]
  end

  test "create returns 422 with invalid params" do
    post "/posts", params: { title: "" }, headers: auth_header
    assert_response :unprocessable_entity

    json = JSON.parse(response.body)
    assert json.key?("errors")
  end

  test "create with attachment enriches bare sgid with blob attributes" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )

    post "/posts", params: {
      title: "With Image",
      content: %(Hello\n\n<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment> \n\nAfter),
      content_format: "markdown",
      status: "published"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    assert_includes json["content"], "action-text-attachment"
    assert_includes json["content"], "sgid="
    assert_includes json["content"], 'url="/rails/active_storage/blobs/redirect/'
    assert_includes json["content"], 'content-type="image/jpeg"'
    assert_includes json["content"], 'filename="space.jpg"'
    assert_not_includes json["content"], "<p><action-text-attachment"
    assert_not_includes json["content"], "<figure"
    assert_not_includes json["content"], "<img"
  end

  test "create with pdf attachment points url at the first-page preview" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("document.pdf").open,
      filename: "document.pdf",
      content_type: "application/pdf"
    )

    post "/posts", params: {
      title: "With PDF",
      content: %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>),
      content_format: "markdown",
      status: "published"
    }, headers: auth_header

    assert_response :created
    json = JSON.parse(response.body)
    # The editor renders this url as an <img>, so it has to be the preview, not
    # the PDF itself, or it falls back to a plain file chip.
    assert_includes json["content"], 'url="/rails/active_storage/representations/redirect/'
    assert_includes json["content"], 'content-type="application/pdf"'
    assert_includes json["content"], 'previewable="true"'
  end

  test "create with invalid attachment sgid returns bad request" do
    post "/posts", params: {
      title: "Bad Image",
      content: %(<action-text-attachment sgid="not-a-valid-sgid"></action-text-attachment>),
      status: "published"
    }, headers: auth_header

    assert_response :bad_request
    assert_equal "Attachment sgid must reference an ActiveStorage::Blob", JSON.parse(response.body)["error"]
  end

  # -- Update --

  test "update changes post attributes" do
    patch "/posts/#{@post.token}", params: { title: "Updated Title" }, headers: auth_header

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "Updated Title", json["title"]
    assert_equal "Updated Title", @post.reload.title
  end

  test "update with an empty link_url turns a link post back into a post" do
    @post.update!(link_url: "https://example.com/article")

    patch "/posts/#{@post.token}", params: { link_url: "" }, headers: auth_header

    assert_response :success
    assert_nil @post.reload.link_url
  end

  test "update with open_graph_image text uses the text-based card" do
    patch "/posts/#{@post.token}", params: { open_graph_image: "text" }, headers: auth_header

    assert_response :success
    assert @post.reload.open_graph_image_suppressed?
  end

  test "update with an uploaded open_graph_image replaces the text-based card" do
    @post.update!(open_graph_image_suppressed: true)
    blob = ActiveStorage::Blob.create_and_upload!(io: file_fixture("space.jpg").open, filename: "space.jpg", content_type: "image/jpeg")

    patch "/posts/#{@post.token}", params: { open_graph_image: blob.attachable_sgid }, headers: auth_header

    assert_response :success
    assert_equal blob, @post.reload.open_graph_image.blob
    assert_not @post.open_graph_image_suppressed?
  end

  test "update rejects an open_graph_image that is not an image" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("notes"), filename: "notes.txt", content_type: "text/plain", identify: false)

    patch "/posts/#{@post.token}", params: { open_graph_image: blob.attachable_sgid }, headers: auth_header

    assert_response :unprocessable_entity
    assert_not @post.reload.open_graph_image.attached?
  end

  test "update reads open_graph_image from markdown front matter" do
    patch "/posts/#{@post.token}", params: { content_format: "markdown", content: "---\nopen_graph_image: text\n---\nHello" }, headers: auth_header

    assert_response :success
    assert @post.reload.open_graph_image_suppressed?
  end

  test "update ignores an unknown open_graph_image value" do
    patch "/posts/#{@post.token}", params: { open_graph_image: "cover.jpg" }, headers: auth_header

    assert_response :success
    assert_not @post.reload.open_graph_image_suppressed?
  end

  test "update can publish a draft" do
    patch "/posts/#{@draft.token}", params: { status: "published" }, headers: auth_header

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "published", json["status"]
    assert_equal "published", @draft.reload.status
  end

  test "update with attachment enriches bare sgid with blob attributes" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )

    patch "/posts/#{@post.token}", params: {
      content: %(Hello again\n\n<action-text-attachment sgid="#{blob.attachable_sgid}" caption="A caption" presentation="gallery"></action-text-attachment>\n\nAfter),
      content_format: "markdown"
    }, headers: auth_header

    assert_response :success
    json = JSON.parse(response.body)
    assert_includes json["content"], 'url="/rails/active_storage/blobs/redirect/'
    assert_includes json["content"], 'caption="A caption"'
    assert_includes json["content"], 'presentation="gallery"'
    assert_not_includes json["content"], "<p><action-text-attachment"
    assert_not_includes json["content"], "<figure"
  end

  test "create turns a markdown image of an uploaded blob into an attachment" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )

    post "/posts", params: {
      title: "Blob image",
      content: "![Stars over a hill](#{rails_blob_url(blob)})",
      content_format: "markdown",
      status: "published"
    }, headers: auth_header

    assert_response :created
    content = JSON.parse(response.body)["content"]
    assert_includes content, 'alt="Stars over a hill"'
    assert_not_includes content, "caption="
    assert_not_includes content, "<img"
    assert_includes @blog.posts.order(:id).last.content.embeds.blobs, blob
  end

  test "create leaves an uploaded image inside a picture element alone" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )

    url = rails_blob_url(blob)

    post "/posts", params: {
      title: "Picture",
      content: %(<figure><picture><source srcset="#{url} 600w"><img src="#{url}" alt="Stars"></picture></figure>),
      status: "published"
    }, headers: auth_header

    assert_response :created
    content = JSON.parse(response.body)["content"]
    assert_includes content, "<picture>"
    assert_includes content, %(<img src="#{url}")
    assert_not_includes content, "action-text-attachment"
  end

  test "update with attachment preserves a client supplied alt" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )

    patch "/posts/#{@post.token}", params: {
      content: %(Hello\n\n<action-text-attachment sgid="#{blob.attachable_sgid}" alt="A boat at sunset"></action-text-attachment>),
      content_format: "markdown"
    }, headers: auth_header

    assert_response :success
    assert_includes JSON.parse(response.body)["content"], 'alt="A boat at sunset"'
  end

  test "an attachment with neither alt nor caption renders without an alt attribute" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )

    patch "/posts/#{@post.token}", params: {
      content: %(Hello\n\n<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>),
      content_format: "markdown"
    }, headers: auth_header

    assert_response :success
    assert_not_includes @post.reload.content.body.to_s, "alt="
  end

  test "update with identical content skips attachment churn" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: file_fixture("space.jpg").open,
      filename: "space.jpg",
      content_type: "image/jpeg"
    )

    post "/posts", params: {
      title: "Image Post",
      content: %(<action-text-attachment sgid="#{blob.attachable_sgid}"></action-text-attachment>),
      status: "published"
    }, headers: auth_header

    created_post = Post.find_by(title: "Image Post")
    stored_html = created_post.content.body.to_html

    assert_no_difference "ActiveStorage::Attachment.count" do
      patch "/posts/#{created_post.token}", params: {
        title: "Image Post Updated",
        content: stored_html
      }, headers: auth_header
    end

    assert_response :success
    assert_equal "Image Post Updated", created_post.reload.title
  end

  test "update returns 422 with invalid params" do
    other = posts(:two)
    patch "/posts/#{@post.token}", params: { slug: other.slug }, headers: auth_header
    assert_response :unprocessable_entity
  end

  test "update cannot modify another blog's post" do
    other_post = posts(:three)
    patch "/posts/#{other_post.token}", params: { title: "Hacked" }, headers: auth_header
    assert_response :not_found
  end

  # -- Destroy --

  test "destroy discards a post" do
    delete "/posts/#{@post.token}", headers: auth_header

    assert_response :no_content
    assert @post.reload.discarded?
  end

  test "destroy permanently deletes a post when permanent=true" do
    assert_difference("Post.count", -1) do
      delete "/posts/#{@post.token}", params: { permanent: true }, headers: auth_header
    end
    assert_response :no_content
  end

  test "destroy cannot discard another blog's post" do
    other_post = posts(:three)
    delete "/posts/#{other_post.token}", headers: auth_header
    assert_response :not_found
  end

  private

    def auth_header(token = "test_api_key_for_fixtures")
      { "Authorization" => "Bearer #{token}" }
    end
end
