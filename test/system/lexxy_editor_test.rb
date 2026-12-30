require "application_system_test_case"

class LexxyEditorTest < ApplicationSystemTestCase
  setup do
    I18n.locale = :en
    @user = users(:vivian)

    access_request = @user.access_requests.create!
    visit access_request_verification_path(token: access_request.token)
  end

  test "editor content uses sentence capitalisation" do
    visit new_app_post_path

    assert_selector "lexxy-editor .lexxy-editor__content", wait: 2

    assert_equal "sentences", editor_content_attribute("autocapitalize")
    assert_equal "on", editor_content_attribute("autocorrect")
    assert_equal "true", editor_content_attribute("spellcheck")

    find("lexxy-editor .lexxy-editor__content").click

    assert_selector "lexxy-editor .lexxy-editor__content[autocapitalize='sentences']", wait: 2
  end

  # Lexical drops any element it has no node for, so before the footnote extension
  # existed simply opening and saving a post silently destroyed its footnotes.
  test "footnotes survive a round trip through the editor" do
    post = @user.blog.posts.create!(title: "Footnotes", content: <<~HTML)
      <p>Some text<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup>.</p>
      <ol data-footnotes><li id="fn-1"><p>The note.</p></li></ol>
    HTML

    visit edit_app_post_path(post)

    value = editor_value
    assert_includes value, %(data-footnote-ref="1")
    assert_includes value, %(id="fnref-1")
    assert_includes value, %(href="#fn-1")
    assert_includes value, "data-footnotes"
    assert_includes value, %(id="fn-1")
    assert_includes value, "The note."
  end

  test "deleting a footnote marker removes its note and renumbers the rest" do
    post = @user.blog.posts.create!(title: "Footnotes", content: <<~HTML)
      <p>First para<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup></p>
      <p>Second para<sup data-footnote-ref="2" id="fnref-2"><a href="#fn-2">2</a></sup></p>
      <ol data-footnotes><li id="fn-1"><p>First note.</p></li><li id="fn-2"><p>Second note.</p></li></ol>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor

    # Each marker ends its paragraph, so :end lands the caret immediately after one
    # with no counting. Backspace then takes the whole marker, it being a token.
    find("lexxy-editor .lexxy-editor__content p", text: "First para").click
    find("lexxy-editor .lexxy-editor__content").send_keys(:end, :backspace)

    assert_selector "lexxy-editor .lexxy-editor__content sup[data-footnote-ref='1']", count: 1, wait: 2

    value = editor_value
    assert_not_includes value, "First note."
    assert_includes value, "Second note."
    # The survivor takes the vacated number, and its note follows.
    assert_includes value, %(data-footnote-ref="1")
    assert_not_includes value, %(data-footnote-ref="2")
    assert_includes value, %(id="fn-1")
  end

  # Markdown lets several references share one definition, and Redcarpet emits
  # exactly that, so the pairing is many-to-one. A one-to-one pairing renumbered the
  # second marker onto a number with no note, and the next pass deleted it.
  test "a footnote referenced twice keeps both markers" do
    post = @user.blog.posts.create!(title: "Footnotes", content: <<~HTML)
      <p>Once<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup> and again<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup>.</p>
      <ol data-footnotes><li id="fn-1"><p>The shared note.</p></li></ol>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor

    assert_selector "lexxy-editor .lexxy-editor__content sup[data-footnote-ref='1']", count: 2
    assert_selector "lexxy-editor .lexxy-editor__content ol[data-footnotes] li", count: 1
    assert_includes editor_value, "The shared note."
  end

  test "footnoting a selected word keeps the word" do
    post = @user.blog.posts.create!(title: "Footnotes", content: "<p>Annotate somewhere</p>")

    visit edit_app_post_path(post)
    wait_for_editor

    # Select "somewhere", then footnote it. insertNodes replaces a selection, so the
    # marker has to go after the word rather than instead of it.
    find("lexxy-editor .lexxy-editor__content p").double_click
    find("lexxy-toolbar > button[name=footnote]").click

    assert_selector "lexxy-editor .lexxy-editor__content ol[data-footnotes] li", wait: 2

    value = editor_value
    assert_includes value, "Annotate somewhere"
    assert_includes value, %(data-footnote-ref="1")
  end

  test "inserting a footnote from inside a footnote does nothing" do
    post = @user.blog.posts.create!(title: "Footnotes", content: <<~HTML)
      <p>One<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup>.</p>
      <ol data-footnotes><li id="fn-1"><p>First note.</p></li></ol>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content ol[data-footnotes] li").click
    find("lexxy-toolbar > button[name=footnote]").click

    assert_selector "lexxy-editor .lexxy-editor__content ol[data-footnotes] li", count: 1
    assert_not_includes editor_value, %(data-footnote-ref="2")
  end

  test "block formatting inside a footnote leaves the note intact" do
    post = @user.blog.posts.create!(title: "Footnotes", content: <<~HTML)
      <p>One<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup>.</p>
      <ol data-footnotes><li id="fn-1"><p>First note.</p></li></ol>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content ol[data-footnotes] li").click
    find("lexxy-toolbar > button[name=quote]").click

    # The command lands on the paragraph inside the note, and the shape transform
    # turns it straight back, so the note keeps its text, number and marker.
    assert_no_selector "lexxy-editor .lexxy-editor__content ol[data-footnotes] blockquote"
    assert_selector "lexxy-editor .lexxy-editor__content ol[data-footnotes] li", count: 1

    # A divider is a decorator rather than an element, so it takes the transform's
    # other branch: removed, not folded into a paragraph. Dispatched as the command
    # the button carries, since the button itself may sit in the overflow menu.
    find("lexxy-editor .lexxy-editor__content ol[data-footnotes] li").click
    evaluate_script(<<~JS)
      (() => {
        const editor = document.querySelector("lexxy-editor").editor
        editor.update(() => editor.dispatchCommand("insertHorizontalDivider"))
      })()
    JS
    assert_no_selector "lexxy-editor .lexxy-editor__content ol[data-footnotes] hr"

    value = editor_value
    assert_includes value, "First note."
    assert_includes value, %(data-footnote-ref="1")
    assert_includes value, %(id="fn-1")
  end

  test "the toolbar inserts a footnote" do
    visit new_app_post_path
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content").click
    find("lexxy-editor .lexxy-editor__content").send_keys("Some text")

    # Direct child of the toolbar, not nested inside the link dropdown: nested,
    # it is misplaced and escapes Lexxy's extension-teardown tagging.
    assert_selector "lexxy-toolbar > button[name=footnote]", count: 1
    find("lexxy-toolbar > button[name=footnote]").click

    assert_selector "lexxy-editor .lexxy-editor__content ol[data-footnotes] li", wait: 2

    find("lexxy-editor .lexxy-editor__content").send_keys("The note")

    value = editor_value
    assert_includes value, %(data-footnote-ref="1")
    assert_includes value, %(id="fn-1")
    assert_includes value, "The note"
  end

  # Lexxy strips [data-lexxy-extension] children before re-running the hook, and it
  # only tags direct children of the toolbar, so a nested button would pile up.
  test "the footnote button is not duplicated when the editor reconnects" do
    visit new_app_post_path
    wait_for_editor
    assert_selector "lexxy-toolbar > button[name=footnote]", count: 1

    visit app_posts_path
    visit new_app_post_path
    wait_for_editor

    assert_selector "lexxy-toolbar > button[name=footnote]", count: 1
  end

  test "the toolbar is ordered by what an author reaches for" do
    visit new_app_post_path
    wait_for_editor

    expected = %w[
      image bold italic format link unordered-list ordered-list
      quote callout footnote code divider file table
      highlight strikethrough underline undo redo
    ]

    assert_equal expected, toolbar_control_names
  end

  test "the toolbar turns a paragraph into a callout and back" do
    visit new_app_post_path
    wait_for_editor

    content = find("lexxy-editor .lexxy-editor__content")
    content.click
    content.send_keys("Heads up")

    find("lexxy-toolbar button[name=callout]").click
    assert_selector "lexxy-editor aside[data-callout=note] p[data-callout-title]", text: "Heads up"

    find("lexxy-toolbar button[name=callout]").click
    assert_no_selector "lexxy-editor aside[data-callout]"
    assert_equal "<p>Heads up</p>", editor_value
  end

  test "the picker on a callout changes its type and keeps the caret" do
    post = @user.blog.posts.create!(title: "Callout", content: <<~HTML)
      <aside data-callout="note"><p data-callout-title>Heads up</p></aside>
      <p>Outside</p>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor
    assert_no_selector ".lexxy-callout-types", visible: true

    find("lexxy-editor p[data-callout-title]").click
    find(".lexxy-callout-types button[value=warning]").click

    assert_selector "lexxy-editor aside[data-callout=warning]"
    assert_selector ".lexxy-callout-types button[value=warning][aria-pressed=true]"

    find("lexxy-editor .lexxy-editor__content").send_keys("!")
    assert_includes editor_value, %(<aside data-callout="warning"><p data-callout-title="">Heads up!</p></aside>)

    find("lexxy-editor p", text: "Outside").click
    assert_no_selector ".lexxy-callout-types", visible: true
  end

  test "the link dialog accepts a path on the blog" do
    post = @user.blog.posts.create!(title: "Links", content: "<p>About</p>")

    visit edit_app_post_path(post)
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content p").double_click
    find("lexxy-toolbar button[name=link]").click

    input = find("lexxy-link-dropdown input")
    input.fill_in(with: "example.com")
    assert_not evaluate_script("document.querySelector('lexxy-link-dropdown input').checkValidity()")

    input.fill_in(with: "/about")
    find("lexxy-link-dropdown button[value=link]").click

    assert_selector "lexxy-editor .lexxy-editor__content a[href='/about']", wait: 2
  end

  test "the link dialog links highlighted text to a post found by searching" do
    target = @user.blog.posts.create!(title: "Quokkas", content: "<p>Marsupials</p>", slug: "quokkas")
    post = @user.blog.posts.create!(title: "Links", content: "<p>About</p>")

    visit edit_app_post_path(post)
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content p").click
    find("lexxy-editor .lexxy-editor__content").send_keys(:end, [ :shift, :home ])
    find("lexxy-toolbar button[name=link]").click
    click_button "Find a post"
    fill_in "Search your posts…", with: "quokkas"
    find_field("Search your posts…").send_keys(:enter)

    assert_selector "lexxy-editor .lexxy-editor__content a[href$='/#{target.slug}']", text: "About", exact_text: true, wait: 2

    find("lexxy-toolbar button[name=link]").click
    click_button "Find a post"
    find_field("Search your posts…").send_keys(:escape)
    assert_no_field "Search your posts…"

    find_field("Enter a URL…").send_keys(:escape)
    assert_no_field "Enter a URL…"
  end

  test "pressing enter while older results are rendering links the post searched for" do
    target = @user.blog.posts.create!(title: "Quokkas", content: "<p>Marsupials</p>", slug: "quokkas", published_at: 1.month.ago)

    visit new_app_post_path
    wait_for_editor

    find("lexxy-toolbar button[name=link]").click
    execute_script(<<~JS)
      document.addEventListener("turbo:before-frame-render", () => {
        const input = document.querySelector("[data-post-links-target=input]")
        input.value = "quokkas"
        input.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true }))
      }, { once: true })
    JS
    click_button "Find a post"

    assert_selector "lexxy-editor .lexxy-editor__content a", text: target.title, exact_text: true, wait: 2
  end

  test "clicking in the editor closes a toolbar menu when the caret stays put" do
    visit new_app_post_path
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content").click
    find("lexxy-toolbar button[name=link]").click
    assert_field "Enter a URL…"

    find("lexxy-editor .lexxy-editor__content").click(x: 0, y: 200)
    assert_no_field "Enter a URL…"
  end

  test "choosing a post with nothing highlighted inserts its title as the link" do
    target = @user.blog.posts.create!(title: "\"Fish & <Chips>\"", content: "<p>Supper</p>", slug: "supper")
    post = @user.blog.posts.create!(title: "Links", content: "<p>See also</p>")

    visit edit_app_post_path(post)
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content p").click
    find("lexxy-editor .lexxy-editor__content").send_keys(:end, " ")
    find("lexxy-toolbar button[name=link]").click
    click_button "Find a post"
    find("#post_links button", text: target.title, wait: 2).click

    assert_selector "lexxy-editor .lexxy-editor__content p", text: "See also #{target.title}", exact_text: true, wait: 2
    assert_selector "lexxy-editor .lexxy-editor__content a[href$='/#{target.slug}']", text: target.title, exact_text: true
  end

  test "the bio editor does not offer footnotes" do
    visit app_settings_about_path

    assert_selector ".lexxy-minimal lexxy-toolbar", wait: 2
    assert_no_selector ".lexxy-minimal lexxy-toolbar button[name=footnote]", visible: true
  end

  # The embed extension is a preview: what it shows is an iframe, but what it saves
  # has to be the link it started from, or every post opened in the editor would be
  # silently rewritten.
  test "a media embed renders as an iframe and saves as the original link" do
    html = %(<p><a href="https://open.spotify.com/track/1234567890abcdef">https://open.spotify.com/track/1234567890abcdef</a></p>)
    post = @user.blog.posts.create!(title: "Embed", content: html)

    visit edit_app_post_path(post)
    wait_for_editor

    assert_selector "lexxy-editor .lexxy-editor__content .media-embed iframe", wait: 5

    # Byte for byte, not merely "contains the link". Anything else and Lexxy would
    # see the value change, fire lexxy:change, and leave an autosave draft behind
    # for a post nobody edited.
    assert_equal html, editor_value
  end

  test "pasting a media link embeds it and leaves room to keep writing" do
    visit new_app_post_path
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content").click
    paste_into_editor("https://open.spotify.com/album/53Rf76kJAhJNtyrxLgKTRa")

    assert_selector "lexxy-editor .lexxy-editor__content .media-embed iframe", wait: 5

    # Pasting arrives as a link node in a live document, so no HTML is parsed and
    # importDOM never runs. Without the caret paragraph the embed is the last node,
    # the selection has nowhere to resolve to, and Lexical drops both.
    find("lexxy-editor .lexxy-editor__content").send_keys("and some words after")

    value = editor_value
    assert_includes value, %(<a href="https://open.spotify.com/album/53Rf76kJAhJNtyrxLgKTRa">)
    assert_includes value, "<p>and some words after</p>"
    assert_not_includes value, "iframe"
  end

  # Claiming a link that shares its block would make Lexical split the block around
  # the embed, tearing the sentence into pieces on the next save. Inline wrappers
  # must not defeat that check: prose beside the <em> is still prose beside the link.
  test "a media link mid-sentence inside formatting stays a link and the sentence survives" do
    html = %(<p>Listen to <em><a href="https://open.spotify.com/album/53Rf">https://open.spotify.com/album/53Rf</a></em> today.</p>)
    post = @user.blog.posts.create!(title: "Embed", content: html)

    visit edit_app_post_path(post)
    wait_for_editor

    assert_no_selector "lexxy-editor .lexxy-editor__content .media-embed"

    value = editor_value
    assert_includes value, "Listen to "
    assert_includes value, " today."
    assert_equal 1, value.scan("<p>").length
  end

  # Trix put several lines in one block separated by <br>. Those URLs embed on the
  # blog, where swapping the <a> leaves the block alone, but stay links in the
  # editor, where a block node mid-paragraph would split it.
  test "a br-separated media link stays a link in the editor" do
    html = %(<div>Some words<br><a href="https://open.spotify.com/album/53Rf">https://open.spotify.com/album/53Rf</a><br>more words</div>)
    post = @user.blog.posts.create!(title: "Embed", content: html)

    visit edit_app_post_path(post)
    wait_for_editor

    assert_no_selector "lexxy-editor .lexxy-editor__content .media-embed"

    value = editor_value
    assert_includes value, "Some words<br>"
    assert_includes value, "<br>more words"
  end

  test "pasting a media link between paragraphs keeps them both" do
    post = @user.blog.posts.create!(title: "Embed", content: "<p>before</p><p>after</p>")

    visit edit_app_post_path(post)
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content p", text: "before").click
    find("lexxy-editor .lexxy-editor__content").send_keys(:end, :enter)
    paste_into_editor("https://open.spotify.com/album/53Rf76kJAhJNtyrxLgKTRa")

    assert_selector "lexxy-editor .lexxy-editor__content .media-embed iframe", wait: 5

    value = editor_value
    assert_includes value, "<p>before</p>"
    assert_includes value, "<p>after</p>"
    assert_includes value, %(<a href="https://open.spotify.com/album/53Rf76kJAhJNtyrxLgKTRa">)
  end

  # An embeddable URL written mid-sentence is prose, not a player, so it keeps the
  # link handling Lexxy gives every other link.
  test "a media link with text beside it stays a link" do
    post = @user.blog.posts.create!(title: "Embed", content: <<~HTML)
      <p>Listen to <a href="https://open.spotify.com/track/1234567890abcdef">https://open.spotify.com/track/1234567890abcdef</a> now</p>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor

    assert_no_selector "lexxy-editor .lexxy-editor__content .media-embed"
    assert_includes editor_value, "Listen to "
  end

  # A link whose text is a title rather than the URL was written deliberately, and
  # replacing it with a player would throw the title away.
  test "a media link with its own text stays a link" do
    post = @user.blog.posts.create!(title: "Embed", content: <<~HTML)
      <p><a href="https://open.spotify.com/track/1234567890abcdef">A good song</a></p>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor

    assert_no_selector "lexxy-editor .lexxy-editor__content .media-embed"
    assert_includes editor_value, "A good song"
  end

  test "nothing can be written after the footnotes" do
    post = @user.blog.posts.create!(title: "Footnotes", content: <<~HTML)
      <p>Some text<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup>.</p>
      <ol data-footnotes><li id="fn-1"><p>The note.</p></li></ol>
    HTML

    visit edit_app_post_path(post)
    wait_for_editor

    find("lexxy-editor .lexxy-editor__content li p", text: "The note.").click
    find("lexxy-editor .lexxy-editor__content").send_keys(:end, :down, " More.")

    assert_selector "lexxy-editor .lexxy-editor__content li p", text: "The note. More.", wait: 2
    assert editor_value.end_with?("</ol>")
  end

  test "pasting an image with uploads used up inserts nothing" do
    UploadQuota.any_instance.stubs(:exceeded?).returns(true)
    visit new_app_post_path
    wait_for_editor
    find("lexxy-editor .lexxy-editor__content").click

    accept_alert("You've used all your free uploads. Subscribe to upload more.") do
      paste_image_file_with_html(%(<img src="https://example.com/photo.png">))
    end

    assert_no_selector "lexxy-editor .lexxy-editor__content figure.attachment"
  end

  test "remote images survive a round trip through the editor" do
    post = @user.blog.posts.create!(title: "Remote", content: <<~HTML)
      <p>Sent by email</p>
      <img src="https://example.com/unfurled.jpg">
      <action-text-attachment url="https://example.com/pasted.png" content-type="image/png"></action-text-attachment>
    HTML

    visit edit_app_post_path(post)

    assert_includes editor_value, "https://example.com/unfurled.jpg"
    assert_includes editor_value, "https://example.com/pasted.png"
  end

  test "opening a post with callouts, galleries and tables leaves no autosave draft" do
    blobs = %w[space.jpg avatar.png].map { |name| ActiveStorage::Blob.create_and_upload!(io: file_fixture(name).open, filename: name) }
    gallery = blobs.map { |blob| ActionText::Attachment.from_attachable(blob, presentation: "gallery").to_html }.join
    post = @user.blog.posts.create!(title: "Rich", content: <<~HTML)
      <aside data-callout="note"><p data-callout-title>Heads up</p><p>Callout body</p></aside>
      <div class="attachment-gallery attachment-gallery--2">#{gallery}</div>
      <pre data-language="ruby">puts "hello"</pre>
      <table><tbody><tr><th><p>Head</p></th></tr><tr><td><p>Cell</p></td></tr></tbody></table>
    HTML

    visit edit_app_post_path(post)
    assert_selector "lexxy-editor .lexxy-editor__content img", count: 2, wait: 5

    value = editor_value
    assert_includes value, %(data-callout="note")
    assert_includes value, "attachment-gallery"
    blobs.each { |blob| assert_includes value, blob.attachable_sgid }
    assert_includes value, %(data-language="ruby")
    assert_includes value, "<table>"
    assert_nil evaluate_script(%(localStorage.getItem("draft-post-#{post.id}")))
  end

  private

    def wait_for_editor
      # The inner content node appears once the web component has initialised.
      assert_selector "lexxy-editor .lexxy-editor__content", wait: 5
    end

    def paste_into_editor(text)
      evaluate_script(<<~JS)
        (() => {
          const content = document.querySelector("lexxy-editor .lexxy-editor__content")
          const clipboardData = new DataTransfer()
          clipboardData.setData("text/plain", #{text.to_json})
          content.dispatchEvent(new ClipboardEvent("paste", { clipboardData, bubbles: true, cancelable: true }))
        })()
      JS
    end

    def paste_image_file_with_html(html)
      png = Base64.strict_encode64(file_fixture("avatar.png").binread)
      execute_script(<<~JS)
        const bytes = Uint8Array.from(atob(#{png.to_json}), (c) => c.charCodeAt(0))
        const clipboardData = new DataTransfer()
        clipboardData.items.add(new File([ bytes ], "avatar.png", { type: "image/png" }))
        clipboardData.setData("text/html", #{html.to_json})
        document.querySelector("lexxy-editor .lexxy-editor__content")
          .dispatchEvent(new ClipboardEvent("paste", { clipboardData, bubbles: true, cancelable: true }))
      JS
    end

    def editor_value
      wait_for_editor
      evaluate_script("document.querySelector('lexxy-editor').value")
    end

    # The name of each control the toolbar holds, in order. Whatever did not fit is
    # inside the overflow menu rather than a direct child, so the order is read from
    # the position Lexxy records on every item.
    def toolbar_control_names
      evaluate_script(<<~JS)
        (() => {
          const toolbar = document.querySelector("lexxy-toolbar")
          const items = Array.from(toolbar.querySelectorAll("[data-position]"))

          return items.sort((a, b) => a.dataset.position - b.dataset.position).map((item) =>
            item.querySelector("[name]")?.getAttribute("name") ?? item.getAttribute("name"))
        })()
      JS
    end

    def editor_content_attribute(attribute)
      evaluate_script(<<~JS)
        document.querySelector("lexxy-editor .lexxy-editor__content").getAttribute(#{attribute.to_json})
      JS
    end
end
