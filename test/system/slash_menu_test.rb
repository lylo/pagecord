require "application_system_test_case"

class SlashMenuTest < ApplicationSystemTestCase
  setup do
    @blog = blogs(:joel)
    @blog.user.update!(features: [ "snippets" ])
    @blog.snippets.create!(name: "books", html: "<b>My books</b>")

    access_request = @blog.user.access_requests.create!
    visit access_request_verification_path(token: access_request.token)
  end

  test "a slash on an empty line inserts a dynamic variable" do
    edit_page "<p>Before</p>"

    open_menu
    type "cont"
    assert_selector ".lexxy-prompt-menu__item[aria-selected]", text: "Contact form"
    type :enter

    assert_selector ".lexxy-editor__content p", text: "{{ contact_form }}"
    assert_match %r{<p>Before</p><p>\{\{ contact_form \}\}\s*</p>}, editor_value
  end

  test "a slash on an empty line inserts a snippet by name" do
    edit_page "<p>Before</p>"

    type :end, :enter, "/"
    find(".lexxy-prompt-menu__item", text: "books").click

    assert_match %r{<p>Before</p><p>\{\{ snippet \| name: books \}\}\s*</p>}, editor_value
  end

  test "a line can start with a slash" do
    edit_page "<p>Before</p>"

    open_menu
    type "search is"
    assert_selector ".lexxy-prompt-menu--empty", visible: :all
    type " here", :enter, "After"

    assert_selector ".lexxy-editor__content p", text: "After"
    assert_includes editor_value, "<p>/search is here</p><p>After</p>"
  end

  test "the arrow keys leave a line that starts with a slash" do
    edit_page "<p>Before</p>"

    open_menu
    type "now"
    assert_selector ".lexxy-prompt-menu--empty", visible: :all
    type :up, :home, "X"

    assert_selector ".lexxy-editor__content p", text: "XBefore"
    assert_includes editor_value, "<p>XBefore</p><p>/now</p>"
  end

  test "a slash within a line is only a slash" do
    edit_page "<p>Before</p>"

    type :end, " and/or"

    assert_selector ".lexxy-editor__content p", text: "Before and/or"
    assert_no_selector ".lexxy-prompt-menu--visible"
  end

  private

    def edit_page(content)
      page_record = @blog.pages.create!(title: "Bookshelf", content: content, status: :published)
      visit edit_app_page_path(page_record)
      find(".lexxy-editor__content", text: "Before").click
    end

    def open_menu
      type :end, :enter, "/"
      assert_selector ".lexxy-prompt-menu--visible"
    end

    def type(*keys)
      find(".lexxy-editor__content").send_keys(*keys)
    end

    def editor_value
      page.evaluate_script("document.querySelector('lexxy-editor').value")
    end
end
