require "test_helper"

class SnippetsRenderingTest < ActionDispatch::IntegrationTest
  HTML = <<~HTML.strip
    <div class="books" data-user="joel"></div>
    <script>
      const url = "https://example.com/books"; if (1 < 2 && url) document.write("<b>\\1</b>")
    </script>
  HTML

  setup do
    @blog = blogs(:joel)
    @blog.user.update!(features: [ "snippets" ])
    @blog.snippets.create!(name: "books", html: HTML)
  end

  test "renders a snippet on a page exactly as it was written" do
    get_page "<p>Before</p><p>{{ snippet | name: books }}</p><p>After</p>"

    assert_includes response.body, "<p>Before</p>#{HTML}<p>After</p>"
  end

  test "finds a snippet whose name is a number or follows a non-breaking space" do
    @blog.snippets.create!(name: "007", html: "<b>Bond</b>")
    @blog.snippets.create!(name: "7", html: "<b>Seven</b>")

    get_page "<p>{{ snippet | name: 007 }}</p>"
    assert_includes response.body, "<b>Bond</b>"

    get_page "<p>{{ snippet | name:&nbsp;books }}</p>"
    assert_includes response.body, HTML
  end

  test "renders a snippet in the middle of a paragraph" do
    get_page "<p>Reading {{ snippet | name: books }} now</p>"

    assert_includes response.body, "<p>Reading #{HTML} now</p>"
  end

  test "loads a page with a snippet in a fresh document" do
    get_page "<p>{{ snippet | name: books }}</p>"
    assert_select "meta[name='turbo-visit-control'][content='reload']"

    get_page "<p>No snippet here</p>"
    assert_select "meta[name='turbo-visit-control']", count: 0
  end

  test "a placeholder written into a page is not a snippet" do
    get_page %(<p>Before</p><span data-snippet="books"></span><p>After</p>)

    assert_not_includes response.body, HTML
  end

  test "leaves the tag alone in a code block" do
    get_page "<pre>{{ snippet | name: books }}</pre>"

    assert_includes response.body, "<pre>{{ snippet | name: books }}</pre>"
  end

  test "shows nothing when a page is restored after its snippet was renamed" do
    page = @blog.pages.create!(title: "Bookshelf", content: "<p>Before</p><p>{{ snippet | name: books }}</p><p>After</p>", status: :published)
    page.discard!
    @blog.snippets.find_by!(name: "books").update!(name: "films")
    page.undiscard!

    get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)

    assert_includes response.body, "<p>Before</p><p>After</p>"
  end

  test "does not render snippets in posts" do
    post = @blog.posts.create!(title: "Books", content: "<p>{{ snippet | name: books }}</p>", status: :published)

    get blog_post_url(subdomain: @blog.subdomain, slug: post.slug)

    assert_not_includes response.body, HTML
  end

  test "turning the feature off changes the page's etag" do
    page = @blog.pages.create!(title: "Bookshelf", content: "<p>{{ snippet | name: books }}</p>", status: :published)
    url = blog_post_url(subdomain: @blog.subdomain, slug: page.slug)
    get url
    etag = response.headers["ETag"]

    travel(1.minute) { @blog.user.update!(features: []) }

    get url, headers: { "If-None-Match" => etag }
    assert_response :success
    assert_not_includes response.body, HTML
  end

  test "leaves the tag as text without the feature" do
    @blog.user.update!(features: [])

    get_page "<p>{{ snippet | name: films }}</p>"

    assert_includes response.body, "<p>{{ snippet | name: films }}</p>"
  end

  test "renders nothing when custom code is switched off" do
    @blog.update!(custom_code_enabled: false)

    get_page "<p>Before</p><p>{{ snippet | name: books }}</p><p>After</p>"

    assert_includes response.body, "<p>Before</p><p>After</p>"
  end

  test "renders nothing once the subscription has lapsed" do
    @blog.user.subscription.update!(cancelled_at: 1.day.ago, next_billed_at: 1.day.ago)

    get_page "<p>Before</p><p>{{ snippet | name: books }}</p><p>After</p>"

    assert_includes response.body, "<p>Before</p><p>After</p>"
  end

  private

    def get_page(content)
      page = @blog.pages.create!(title: "Bookshelf #{SecureRandom.hex(2)}", content: content, status: :published)
      get blog_post_url(subdomain: @blog.subdomain, slug: page.slug)
      assert_response :success
    end
end
