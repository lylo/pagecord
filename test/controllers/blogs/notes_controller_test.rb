require "test_helper"

class Blogs::NotesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @blog = blogs(:joel)
    @blog.user.update!(features: [ "notes" ])
    @blog.update!(notes_enabled: true)

    @page = posts(:about)
    @page.update!(title: "Lately", slug: "lately", content: "<p>Small things.</p><p>{{ notes }}</p>")

    host_subdomain! @blog.subdomain
  end

  test "a page lists notes, latest first" do
    get "/lately"

    assert_response :success
    assert_select "h1", text: "Lately"
    assert_select ".post-body", text: /Small things/
    assert_select ".notes .note", count: 2
    assert_select ".note:first-child .note-text", text: /eating chips/
    assert_select "a.u-url[href$=?]", "/notes/#{notes(:older).token}"
    assert_select "link[rel=alternate][type='application/rss+xml']", count: 1
  end

  test "a page can limit how many it shows" do
    @page.update!(content: "<p>{{ notes | limit: 1 }}</p>")

    get "/lately"

    assert_select ".note", count: 1
    assert_select ".note-text", text: /eating chips/
  end

  test "a page can show one year's notes, in the writer's timezone" do
    @blog.user.update!(timezone: "Auckland")
    notes(:older).update_columns(created_at: Time.utc(2023, 12, 31, 12))
    notes(:latest).update_columns(created_at: Time.utc(2024, 12, 31, 12))
    @page.update!(content: "<p>{{ notes | year: 2024 }}</p>")

    get "/lately"

    assert_select ".note", count: 1
    assert_select ".note-text", text: "Taking the coast road home"
  end

  test "a page can show the oldest notes first" do
    @page.update!(content: "<p>{{ notes | sort: asc }}</p>")

    get "/lately"

    assert_select ".note", count: 2
    assert_select ".note:first-child .note-text", text: "Taking the coast road home"
  end

  test "a page shows no notes for a year that isn't one" do
    @page.update!(content: "<p>{{ notes | year: soon }}</p>")

    get "/lately"

    assert_response :success
    assert_select ".note", count: 0
  end

  test "a page can live at /note beside the feed" do
    @page.update!(slug: "notes")

    get "/notes"
    assert_response :success
    assert_select ".notes .note", count: 2

    get "/notes.rss"
    assert_equal "application/rss+xml", response.media_type
  end

  test "posts can be filed under /notes/ too" do
    @blog.update!(post_url_format: "prefix", post_url_prefix: "notes")
    untitled = @blog.posts.create!(content: "No title here", slug: SecureRandom.hex(16))
    embedded = @blog.posts.create!(title: "Embedded", content: "A post")

    [ untitled, embedded ].each do |post|
      get "/notes/#{post.slug}"
      assert_response :success
      assert_select "article.post"
    end

    get "/notes/#{notes(:older).token}"
    assert_select ".note-text", text: "Taking the coast road home"
  end

  test "finds the blog by its subdomain on the default domain" do
    blogs(:annie).update_columns(custom_domain: "#{@blog.subdomain}.example.com")

    get blog_note_path(notes(:older))
    assert_response :success

    get blog_notes_feed_path
    assert_equal "application/rss+xml", response.media_type
  end

  test "a page shows nothing while notes are off" do
    @blog.update!(notes_enabled: false)

    get "/lately"
    assert_response :success
    assert_select ".note", count: 0
    assert_no_match "{{ notes }}", response.body

    get "/notes/#{notes(:older).token}"
    assert_response :not_found
  end

  test "loads older notes as you scroll" do
    now = Time.current
    Note.insert_all!(Array.new(29) { |i| { blog_id: @blog.id, token: SecureRandom.hex(16), text: "Older #{i}", created_at: now - 1.year - i.days, updated_at: now } })

    get "/lately"
    assert_select ".note", count: 30
    assert_select "turbo-frame#notes-page-2[loading=lazy][src=?]", "/notes/embedded/2"

    get "/notes/embedded/2"
    assert_response :success
    assert_select "turbo-frame#notes-page-2 .note", count: 1
    assert_select "turbo-frame[src]", count: 0

    get "/notes/embedded/3"
    assert_response :gone

    get "/notes/embedded/0"
    assert_response :not_found
  end

  test "keeps to the year and order as more notes load" do
    now = Time.current
    Note.insert_all!(Array.new(31) { |i| { blog_id: @blog.id, token: SecureRandom.hex(16), text: "Older #{i}", created_at: Time.utc(2024, 6, 30) - i.days, updated_at: now } })
    notes(:older).update_columns(created_at: Time.utc(2023, 6, 1))
    @page.update!(content: "<p>{{ notes | year: 2024 }}</p>")

    get "/lately"
    assert_select ".note", count: 30
    assert_select "turbo-frame#notes-2024-page-2[src=?]", "/notes/embedded/2?year=2024"

    get "/notes/embedded/2?year=2024"
    assert_select "turbo-frame#notes-2024-page-2 .note", count: 1
    assert_select ".note-text", text: "Older 30"
    assert_select "turbo-frame[src]", count: 0

    @page.update!(content: "<p>{{ notes | year: 2024 | sort: asc }}</p>")

    get "/lately"
    assert_select ".note:first-child .note-text", text: "Older 30"
    assert_select "turbo-frame#notes-2024-asc-page-2[src=?]", "/notes/embedded/2?sort=asc&year=2024"

    get "/notes/embedded/2?sort=asc&year=2024"
    assert_select "turbo-frame#notes-2024-asc-page-2 .note", count: 1
    assert_select ".note-text", text: "Older 0"
  end

  test "shows a single note and keeps it out of search engines" do
    get blog_note_path(notes(:older))

    assert_response :success
    assert_select "title", text: /\ATaking the coast road home - /
    assert_select ".note-text", text: "Taking the coast road home"
    assert_select "meta[name=robots][content*=noindex]"
  end

  test "counts views of the page listing notes but not of a single note" do
    get "/lately"
    assert_select "[data-controller=pv][data-pv-post-token-value=?]", @page.token

    get blog_note_path(notes(:older))
    assert_select "[data-controller=pv]", count: 0
  end

  test "can't show another blog's note" do
    host_subdomain! blogs(:vivian).subdomain
    blogs(:vivian).user.update!(features: [ "notes" ])
    blogs(:vivian).update!(notes_enabled: true)

    get blog_note_path(notes(:older))

    assert_response :not_found
  end

  test "links web addresses for subscribers" do
    get blog_note_path(notes(:latest))

    assert_select ".note-text a[href=?]", "https://example.com/tides?a=1&b=2"

    @blog.update!(external_links_in_new_tab: true)
    get blog_note_path(notes(:latest))

    assert_select ".note-text a[target=_blank][rel=noopener]"
  end

  test "shortens a long link's text and keeps its address" do
    url = "https://www.example.com/A-Very-Long-Book-Title/dp/B0ABC12345?crid=2K&keywords=sea"
    note = @blog.notes.create!(text: "Loved #{url}")

    get blog_note_path(note)

    assert_select ".note-text a[href=?]", url, text: "example.com/A-Very-Long-Book-…"

    get blog_notes_feed_path

    assert_includes Nokogiri::XML(response.body).at_css("item description").text, ">#{ERB::Util.h(url)}</a>"
  end

  test "leaves web addresses as text on a free blog" do
    @blog.user.subscription.destroy!

    [ blog_note_path(notes(:latest)), "/lately" ].each do |path|
      get path

      assert_select ".note-text", text: %r{https://example\.com/tides\?a=1&b=2}
      assert_select ".note-text a", count: 0
    end
  end

  test "escapes markup" do
    note = @blog.notes.create!(text: %(<script>alert(1)</script> https://example.com/"onmouseover="alert(1)))

    [ blog_note_path(note), "/lately" ].each do |path|
      get path

      assert_select ".note-text script", count: 0
      assert_select ".note-text [onmouseover]", count: 0
      assert_select ".note-text", text: /<script>alert\(1\)/
    end
  end

  test "has its own feed" do
    get blog_notes_feed_path

    assert_response :success
    assert_equal "application/rss+xml", response.media_type

    items = Nokogiri::XML(response.body).css("item")
    assert_equal 2, items.size
    assert_includes items.first.at_css("description").text, "eating chips"
    assert_nil items.first.at_css("title")
    assert items.first.at_css("guid").text.end_with?("/notes/#{notes(:latest).token}")
  end

  test "the feed shows image links as pictures" do
    @blog.notes.create!(text: %(<b>Look</b> https://example.com/cat.jpg))

    get blog_notes_feed_path
    description = Nokogiri::HTML5.fragment(Nokogiri::XML(response.body).at_css("item description").text)
    assert_equal "https://example.com/cat.jpg", description.at_css("img")["src"]
    assert_nil description.at_css("b")
    assert_includes description.text, "<b>Look</b>"

    @blog.user.subscription.destroy!

    get blog_notes_feed_path
    description = Nokogiri::HTML5.fragment(Nokogiri::XML(response.body).at_css("item description").text)
    assert_equal "https://example.com/cat.jpg", description.at_css("img")["src"]
    assert_nil description.at_css("a")
  end

  test "stays out of the main feed" do
    get blog_feed_xml_path

    assert_no_match "coast road home", response.body
  end

  test "a password protected blog asks for the password" do
    @blog.update!(use_password: true, password: "seashells")

    [ blog_note_path(notes(:older)), blog_embedded_notes_path(1), blog_notes_feed_path ].each do |path|
      get path
      assert_response :unauthorized
    end

    get blog_notes_feed_path(key: @blog.feed_token)
    assert_response :success
  end

  test "works on a custom domain" do
    blog = blogs(:annie)
    blog.user.update!(features: [ "notes" ])
    blog.update!(notes_enabled: true)
    note = blog.notes.create!(text: "From my own domain")
    host! blog.custom_domain

    get blog_note_path(note)

    assert_response :success
    assert_select ".note-text", text: "From my own domain"
  end
end
