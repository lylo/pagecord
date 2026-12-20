require "test_helper"

class Blog::SnippetTest < ActiveSupport::TestCase
  setup do
    @blog = blogs(:joel)
    @blog.user.update!(features: [ "snippets" ])
  end

  test "normalises the name and rejects anything that can't be typed in a tag" do
    assert_equal "my-books", @blog.snippets.create!(name: " My-Books ", html: "<p>Books</p>").name

    [ "my books", "books|all", "books}}", "-books" ].each do |name|
      assert_not @blog.snippets.build(name: name, html: "<p>Books</p>").valid?, name
    end
  end

  test "a name is unique to its blog" do
    @blog.snippets.create!(name: "books", html: "<p>Books</p>")

    assert_not @blog.snippets.build(name: "Books", html: "<p>Books</p>").valid?
    assert blogs(:annie).snippets.build(name: "books", html: "<p>Books</p>").valid?
  end

  test "rejects code over the size limit" do
    snippet = @blog.snippets.build(name: "books", html: "a" * (Blog::Snippet::MAX_HTML_SIZE + 1))

    assert_not snippet.valid?
    assert_includes snippet.errors[:html], "is too large (maximum is 32KB)"
  end

  test "a blog can't go over its limit of snippets" do
    @blog.snippets.create!(name: "books", html: "<p>Books</p>")

    stub_const(Blog::Snippet, :MAX_PER_BLOG, 1) do
      snippet = @blog.snippets.build(name: "films", html: "<p>Films</p>")

      assert_not snippet.valid?
      assert_includes snippet.errors[:base], "You can have up to 1 snippets"
    end
  end

  test "finds the kept pages that use a snippet" do
    snippet = @blog.snippets.create!(name: "books", html: "<p>Books</p>")
    used = create_page("Used", "<p>{{ snippet | name: Books }}</p>")
    draft = create_page("Draft", "<p>{{ snippet name: 'books' }}</p>", status: :draft)
    quoted = create_page("Quoted", "<p>{{ snippet | name: “books” }}</p>")
    split = create_page("Split", "<p>{<font>{</font> snippet | name: books }}</p>")
    create_page("Code", "<pre>{{ snippet | name: books }}</pre>")
    @blog.snippets.create!(name: "books-2", html: "<p>More books</p>")
    create_page("Other", "<p>{{ snippet | name: books-2 }}</p>")
    create_page("Trashed", "<p>{{ snippet | name: books }}</p>").discard!
    @blog.posts.create!(title: "Post", content: "<p>{{ snippet | name: books }}</p>")

    assert_equal [ draft, quoted, split, used ], snippet.pages
  end

  test "a snippet can't be renamed or deleted while a page uses it" do
    snippet = @blog.snippets.create!(name: "books", html: "<p>Books</p>")
    page = create_page("Bookshelf", "<p>{{ snippet | name: books }}</p>")

    assert_not snippet.update(name: "films")
    assert_includes snippet.errors[:name], "can't be changed while it's used on Bookshelf"
    assert snippet.reload.update(html: "<p>More books</p>")
    assert_not snippet.destroy

    page.update!(content: "<p>Nothing here</p>")

    assert snippet.update(name: "films")
    assert snippet.destroy
  end

  test "deleting a blog deletes snippets that are in use" do
    blog = blogs(:annie)
    blog.user.update!(features: [ "snippets" ])
    snippet = blog.snippets.create!(name: "books", html: "<p>Books</p>")
    blog.pages.create!(title: "Bookshelf", content: "<p>{{ snippet | name: books }}</p>")

    blog.destroy!

    assert_not Blog::Snippet.exists?(snippet.id)
  end

  test "editing a snippet touches the blog" do
    snippet = @blog.snippets.create!(name: "books", html: "<p>Books</p>")

    assert_changes -> { @blog.reload.updated_at } do
      travel(1.minute) { snippet.update!(html: "<p>More books</p>") }
    end
  end

  private

    def create_page(title, content, **attributes)
      @blog.pages.create!(title: title, content: content, **attributes)
    end
end
