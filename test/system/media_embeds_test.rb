require "application_system_test_case"

class MediaEmbedsTest < ApplicationSystemTestCase
  setup do
    @blog = blogs(:joel)
  end

  test "a link on its own line becomes an embed" do
    post = publish(%(<p><a href="https://open.spotify.com/album/53Rf">https://open.spotify.com/album/53Rf</a></p>))

    use_subdomain(@blog.subdomain)
    visit blog_post_path(post.slug)

    assert_selector "article iframe[src*='open.spotify.com/embed']", wait: 5
  end

  test "a note that is only a link becomes an embed in the list, as you scroll and on its own page" do
    @blog.user.update!(features: [ "notes" ])
    @blog.update!(notes_enabled: true)
    link = "https://open.spotify.com/album/53Rf"
    posts(:about).update!(slug: "scrolling-notes", content: "<p>{{ notes }}</p>")
    first = @blog.notes.create!(text: link)
    now = Time.current
    Note.insert_all!(Array.new(30) { |i| { blog_id: @blog.id, token: SecureRandom.hex(16), text: "Filler", created_at: now - 1.week - i.days, updated_at: now } })
    @blog.notes.create!(text: link, created_at: 1.year.ago)

    use_subdomain(@blog.subdomain)
    visit blog_post_path(posts(:about).slug)
    assert_selector ".note iframe[src*='open.spotify.com/embed']", count: 1, wait: 5

    execute_script("window.scrollTo(0, document.body.scrollHeight)")
    assert_selector "turbo-frame .note iframe[src*='open.spotify.com/embed']", count: 1, visible: :all, wait: 5

    visit blog_note_path(first)
    assert_selector ".note iframe[src*='open.spotify.com/embed']", count: 1, wait: 5
  end

  test "a link in a note shows its player or image below the text" do
    @blog.user.update!(features: [ "notes" ])
    @blog.update!(notes_enabled: true)
    link = "https://open.spotify.com/album/53Rf"
    posts(:about).update!(slug: "linked-notes", content: "<p>{{ notes }}</p>")
    @blog.notes.destroy_all
    use_subdomain(@blog.subdomain)
    image = "#{Capybara.app_host}/apple-touch-icon.png"
    ending = @blog.notes.create!(text: "On repeat today #{link}")
    @blog.notes.create!(text: "Playing #{link} all day")
    @blog.notes.create!(text: "Look #{image}")

    visit blog_post_path(posts(:about).slug)
    assert_selector ".note .note-embed iframe[src*='open.spotify.com/embed']", count: 2, visible: :all, wait: 5
    assert_selector ".note-text", text: /\AOn repeat today\z/
    assert_selector ".note-text", text: "Playing open.spotify.com/album/53Rf all day"
    assert_selector ".note-text", text: /\ALook\z/
    assert_selector ".note-embed img[src='#{image}']"

    visit blog_note_path(ending)
    assert_selector ".note-embed iframe", count: 1, wait: 5
    assert_selector ".note-text", text: /\AOn repeat today\z/
  end

  test "a free blog shows the player and leaves other links as text" do
    @blog.user.update!(features: [ "notes" ])
    @blog.user.subscription.destroy!
    @blog.update!(notes_enabled: true)
    posts(:about).update!(slug: "free-notes", content: "<p>{{ notes }}</p>")
    @blog.notes.destroy_all
    @blog.notes.create!(text: "On repeat today https://open.spotify.com/album/53Rf")
    @blog.notes.create!(text: "Reading https://example.com/tides")

    use_subdomain(@blog.subdomain)
    visit blog_post_path(posts(:about).slug)
    assert_selector ".note .note-embed iframe[src*='open.spotify.com/embed']", count: 1, wait: 5
    assert_selector ".note-text", text: /\AOn repeat today\z/
    assert_selector ".note-text", text: "Reading https://example.com/tides"
    assert_no_selector ".note-text a"
  end

  # A URL with prose beside it is a sentence, and a block-level player would break
  # the line in half. The editor leaves these alone, so the published post has to
  # as well, or writing one thing and reading another.
  test "a link in the middle of a sentence stays a link" do
    post = publish(%(<p>Listen to <a href="https://open.spotify.com/album/53Rf">https://open.spotify.com/album/53Rf</a> today.</p>))

    use_subdomain(@blog.subdomain)
    visit blog_post_path(post.slug)

    assert_selector "article a[href='https://open.spotify.com/album/53Rf']"
    assert_no_selector "article iframe"
  end

  # Inline wrappers must not defeat the sentence rule: prose beside the <em> is
  # still prose beside the link.
  test "a link mid-sentence inside formatting stays a link" do
    post = publish(%(<p>Listen to <em><a href="https://open.spotify.com/album/53Rf">https://open.spotify.com/album/53Rf</a></em> today.</p>))

    use_subdomain(@blog.subdomain)
    visit blog_post_path(post.slug)

    assert_selector "article a[href='https://open.spotify.com/album/53Rf']"
    assert_no_selector "article iframe"
  end

  # Trix put several lines in one block separated by <br>, so a link can be alone on
  # its line without being alone in its paragraph.
  test "a link alone on a line separated by breaks becomes an embed" do
    post = publish(%(<div>Some words<br><a href="https://open.spotify.com/album/53Rf">https://open.spotify.com/album/53Rf</a><br>more words</div>))

    use_subdomain(@blog.subdomain)
    visit blog_post_path(post.slug)

    assert_selector "article iframe[src*='open.spotify.com/embed']", wait: 5
  end

  private
    def publish(html)
      @blog.posts.create!(title: "Embeds", content: html, published_at: Time.current)
    end
end
