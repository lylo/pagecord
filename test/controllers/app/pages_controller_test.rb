require "test_helper"

class App::PagesControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest

  setup do
    @user = users(:joel)
    login_as @user

    @blog = blogs(:joel)
    @page = posts(:about)  # This is now a Post with is_page: true
    @draft_page = posts(:draft_page)
  end

  test "should sort pages by remembered preference" do
    @page.update_columns(title: "Archive Page", updated_at: 2.days.ago)
    posts(:contact).update_columns(title: "Fresh Notes", updated_at: 1.hour.ago)

    patch app_pages_sort_order_path, params: { sort_order: { by: "updated" } }
    get app_pages_path

    assert_response :success
    assert_operator response.body.index("Fresh Notes"), :<, response.body.index("Archive Page")
  end

  # Turbo prefetches links on hover, so a GET that wrote the preference
  # reordered the list as soon as the cursor crossed the sort buttons.
  test "visiting the index never writes the sort preference" do
    @page.update_columns(title: "Archive Page", updated_at: 2.days.ago)
    posts(:contact).update_columns(title: "Fresh Notes", updated_at: 1.hour.ago)

    get app_pages_path(sort: "updated")

    assert_response :success
    assert_operator response.body.index("Archive Page"), :<, response.body.index("Fresh Notes")
  end

  test "should search pages" do
    Post.update_search_vectors

    get app_pages_path(search: "contact")

    assert_select "turbo-frame#pages a", text: "Contact"
    assert_select "turbo-frame#pages a", text: "About", count: 0
  end

  test "should get new" do
    get new_app_page_path
    assert_response :success
    assert_select "button[aria-label='Page ideas and help']"
    assert_select "button[data-hotkey='?']"
    assert_includes response.body, "{{ contact_form }}"
    assert_includes response.body, "{{ posts_by_year }}"
    assert_includes response.body, "https://help.pagecord.com/dynamic-variables-for-pages#recent-posts-on-your-home-page"
    assert_includes response.body, "https://help.pagecord.com/dynamic-variables-for-pages#posts-by-year"
  end

  test "should create page" do
    assert_difference("@blog.pages.count") do
      post app_pages_path, params: {
        context_blog_id: @blog.id,
        post: {
          title: "New Page",
          content: "Page content"
        }
      }
    end

    page = @blog.pages.last
    assert page.page?
    assert_redirected_to app_pages_path(tab: "published")
  end

  test "should create draft page" do
    assert_difference("@blog.pages.count") do
      post app_pages_path, params: {
        context_blog_id: @blog.id,
        post: {
          title: "Test Draft Page",
          content: "Draft content",
          status: "draft"
        }
      }
    end

    page = @blog.pages.last
    assert page.page?
    assert page.draft?
  end

  test "should get edit" do
    get edit_app_page_path(@page)
    assert_response :success
    assert_select "button[aria-label='Page ideas and help']"
  end

  test "edit shows the settings panel" do
    get edit_app_page_path(@page)

    assert_select "[data-controller~=settings-panel]"
    assert_select "h2", text: "Page settings"
  end

  test "should not create page when form blog context does not match session blog" do
    assert_no_difference("@blog.pages.count") do
      post app_pages_path, params: {
        context_blog_id: users(:elliot).blog.id,
        post: {
          title: "New Page",
          content: "Page content"
        }
      }
    end

    assert_response :unprocessable_entity
    assert_includes response.body, "Your browser session changed while you were editing."
    assert_includes response.body, "New Page"
  end

  test "should update page" do
    patch app_page_path(@page), params: {
      post: {
        title: "Updated About",
        content: "Updated content"
      }
    }

    @page.reload
    assert_equal "Updated About", @page.title
    assert_redirected_to app_pages_path(tab: "published")
  end

  test "should update page as draft" do
    patch app_page_path(@page), params: {
      post: {
        title: "Draft Update",
        content: "Draft content",
        status: "draft"
      }
    }

    @page.reload
    assert_equal "Draft Update", @page.title
    assert @page.draft?
  end

  test "should permanently delete page" do
    page_to_destroy = @blog.pages.first
    page_to_destroy.discard!

    assert_difference("@blog.pages.count", -1) do
      delete app_page_path(page_to_destroy)
    end
    assert_redirected_to app_pages_trash_path
  end

  test "should not access other user's pages" do
    other_blog = blogs(:elliot)
    other_page = other_blog.posts.create!(
      title: "Other Page",
      content: "Other content",
      is_page: true
    )

    get app_page_path(other_page)
    assert_response :not_found
  end

  test "should not create page without title" do
    assert_no_difference("@blog.pages.count") do
      post app_pages_path, params: {
        context_blog_id: @blog.id,
        post: {
          content: "Content without title"
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "should not create page without content" do
    assert_no_difference("@blog.pages.count") do
      post app_pages_path, params: {
        context_blog_id: @blog.id,
        post: {
          title: "Title without content"
        }
      }
    end

    assert_response :unprocessable_entity
  end

  test "should set page as home page" do
    assert_nil @blog.home_page_id

    post app_page_home_page_path(@page)

    @blog.reload
    assert_equal @page.id, @blog.home_page_id
    assert_redirected_to app_pages_path
    assert_equal "Home page set!", flash[:notice]
  end

  test "should not set other user's page as home page" do
    other_blog = blogs(:elliot)
    other_page = other_blog.posts.create!(
      title: "Other Page",
      content: "Other content",
      is_page: true,
      status: :published
    )

    post app_page_home_page_path(other_page.token)

    assert_response :not_found
    @blog.reload
    assert_nil @blog.home_page_id
  end

  test "should set draft page as home page" do
    assert_nil @blog.home_page_id

    post app_page_home_page_path(@draft_page)

    @blog.reload
    assert_equal @draft_page.id, @blog.home_page_id
    assert_redirected_to app_pages_path
    assert_equal "Home page set!", flash[:notice]
  end

  test "should update page with open graph image" do
    image = fixture_file_upload("avatar.png", "image/png")

    patch app_page_path(@page), params: { post: { open_graph_image: image } }

    assert_redirected_to app_pages_path(tab: "published")
    assert @page.reload.open_graph_image.attached?
  end

  test "should update page with open_graph_image_suppressed" do
    patch app_page_path(@page), params: { post: { open_graph_image_suppressed: true } }

    assert_redirected_to app_pages_path(tab: "published")
    assert @page.reload.open_graph_image_suppressed?
  end

  test "rejects a page that uses a snippet that doesn't exist" do
    users(:joel).update!(features: [ "snippets" ])
    page = blogs(:joel).pages.create!(title: "Bookshelf", content: "<p>Books</p>")

    patch app_page_path(page), params: { post: { title: "Bookshelf", content: "<p>{{ snippet | name: films }}</p>" } }

    assert_response :unprocessable_entity
    assert_select ".field-error", text: "Content uses a snippet that doesn't exist: films"
    assert_equal "Books", page.reload.content.to_plain_text
  end

  test "rejects a snippet tag that only forms once the page is rendered" do
    users(:joel).update!(features: [ "snippets" ])
    page = blogs(:joel).pages.create!(title: "Bookshelf", content: "<p>Books</p>")

    patch app_page_path(page), params: { post: { title: "Bookshelf", content: "<p>{<font>{</font> snippet | name: films }}</p>" } }

    assert_response :unprocessable_entity
    assert_select ".field-error", text: "Content uses a snippet that doesn't exist: films"
  end

  test "rejects a snippet tag with no name" do
    users(:joel).update!(features: [ "snippets" ])
    page = blogs(:joel).pages.create!(title: "Bookshelf", content: "<p>Books</p>")

    patch app_page_path(page), params: { post: { title: "Bookshelf", content: "<p>{{ snippet }}</p>" } }

    assert_response :unprocessable_entity
    assert_select ".field-error", text: "Content has a snippet tag with no name. Write it as {{ snippet | name: your-snippet }}"
  end

  test "the slash menu offers snippets only while custom code is on" do
    users(:joel).update!(features: [ "snippets" ])
    blog = blogs(:joel)
    blog.snippets.create!(name: "books", html: "<p>Books</p>")

    get new_app_page_path
    assert_select "lexxy-prompt-item[search='books']"

    blog.update!(custom_code_enabled: false)

    get new_app_page_path
    assert_select "lexxy-prompt-item[search='books']", count: 0
  end
end
