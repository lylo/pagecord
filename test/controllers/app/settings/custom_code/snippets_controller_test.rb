require "test_helper"

class App::Settings::CustomCode::SnippetsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @blog = blogs(:joel)
    @snippet = @blog.snippets.create!(name: "books", html: "<p>Books</p>")
    users(:joel, :vivian).each { it.update!(features: [ "snippets" ]) }
    login_as users(:joel)
  end

  test "snippets are hidden without the feature" do
    users(:joel).update!(features: [])

    get app_settings_custom_code_url
    assert_select "a[href='#{new_app_settings_custom_code_snippet_path}']", count: 0
    assert_select "label", text: "Head and body code enabled"

    get edit_app_settings_custom_code_snippet_url(@snippet)
    assert_redirected_to app_settings_custom_code_url

    assert_no_difference -> { Blog::Snippet.count } do
      post app_settings_custom_code_snippets_url, params: { blog_snippet: { name: "films", html: "<p>Films</p>" } }
      delete app_settings_custom_code_snippet_url(@snippet)
    end
  end

  test "creates a snippet" do
    post app_settings_custom_code_snippets_url, params: { blog_snippet: { name: "films", html: "<p>Films</p>" } }

    assert_redirected_to app_settings_custom_code_url
    assert_equal "<p>Films</p>", @blog.snippets.find_by!(name: "films").html
  end

  test "shows errors for an invalid snippet" do
    post app_settings_custom_code_snippets_url, params: { blog_snippet: { name: "my films", html: "<p>Films</p>" } }

    assert_response :unprocessable_entity
    assert_select ".field-error", text: /can only contain letters, numbers and hyphens/
  end

  test "updates a snippet" do
    get edit_app_settings_custom_code_snippet_url(@snippet)
    assert_response :success

    patch app_settings_custom_code_snippet_url(@snippet), params: { blog_snippet: { html: "<p>New</p>" } }

    assert_equal "<p>New</p>", @snippet.reload.html
  end

  test "a snippet in use links to its pages and can't be deleted" do
    page = @blog.pages.create!(title: "Bookshelf", content: "<p>{{ snippet | name: books }}</p>")

    get app_settings_custom_code_url
    assert_select "a[href='#{edit_app_page_path(page)}']", text: "Bookshelf"

    delete app_settings_custom_code_snippet_url(@snippet)

    assert Blog::Snippet.exists?(@snippet.id)
    assert_equal "This snippet is used on Bookshelf. Remove it from there first.", flash[:alert]
  end

  test "a snippet in use can't be renamed" do
    @blog.pages.create!(title: "Bookshelf", content: "<p>{{ snippet | name: books }}</p>")

    patch app_settings_custom_code_snippet_url(@snippet), params: { blog_snippet: { name: "films", html: "<p>Books</p>" } }

    assert_response :unprocessable_entity
    assert_select ".field-error", text: "can't be changed while it's used on Bookshelf"
    assert_equal "books", @snippet.reload.name
  end

  test "a snippet on the home page links to the home page editor" do
    @blog.update!(home_page: @blog.pages.create!(title: "Welcome", content: "<p>{{ snippet | name: books }}</p>"))

    get app_settings_custom_code_url

    assert_select "a[href='#{edit_app_home_page_path}']", text: "Welcome"
  end

  test "cannot edit another blog's snippet" do
    other = blogs(:annie).snippets.create!(name: "films", html: "<p>Films</p>")

    patch app_settings_custom_code_snippet_url(other), params: { blog_snippet: { html: "<p>Mine</p>" } }

    assert_response :not_found
    assert_equal "<p>Films</p>", other.reload.html
  end

  test "can read and delete but not add or change a snippet without a subscription" do
    login_as users(:vivian)
    snippet = blogs(:vivian).snippets.create!(name: "films", html: "<p>Films</p>")

    get edit_app_settings_custom_code_snippet_url(snippet)
    assert_select "textarea[disabled]", text: "<p>Films</p>"

    get new_app_settings_custom_code_snippet_url
    assert_redirected_to app_settings_custom_code_url

    patch app_settings_custom_code_snippet_url(snippet), params: { blog_snippet: { html: "<p>New</p>" } }
    assert_equal "<p>Films</p>", snippet.reload.html

    assert_no_difference -> { Blog::Snippet.count } do
      post app_settings_custom_code_snippets_url, params: { blog_snippet: { name: "books", html: "<p>Books</p>" } }
    end

    delete app_settings_custom_code_snippet_url(snippet)

    assert_not Blog::Snippet.exists?(snippet.id)
  end
end
