require "test_helper"
require "open-uri"
require "mocha/minitest"

class Blog::ExportTest < ActiveSupport::TestCase
  setup do
    @blog = blogs(:joel)
  end

  def setup_post_with_image
    @post = @blog.posts.new(title: "Test Post")
    @post.content = ActionText::Content.new(<<~HTML)
      <div class="lexxy-content">
        <p>Here is an image:</p>
        <action-text-attachment sgid="123" content-type="image/jpeg" url="http://localhost:3000/rails/active_storage/blobs/redirect/abc123/test%20image.jpg">
          <figure>
            <img src="http://localhost:3000/rails/active_storage/blobs/redirect/abc123/test%20image.jpg" alt="Test">
          </figure>
        </action-text-attachment>
      </div>
      HTML
    @post.save!

    @image_data = "fake image data"
    fake_image = StringIO.new(@image_data)

    # Mock the images the other fixture posts point at
    URI.stubs(:open).with(anything, read_timeout: 30, redirect: true).yields(StringIO.new("fixture image data"))

    # Mock the test image URL - use yields for block form of URI.open
    URI.expects(:open).with("http://localhost:3000/rails/active_storage/blobs/redirect/abc123/test%20image.jpg", read_timeout: 30, redirect: true).yields(fake_image)
  end

  def exported_files(format)
    URI.stubs(:open).yields(StringIO.new("fixture image data"))
    export = Blog::Export.create!(blog: @blog.reload, format: format)
    export.perform

    Zip::File.open_buffer(StringIO.new(export.file.download)) do |zip|
      return zip.select { |entry| entry.name.match?(/\.(html|md)\z/) }.to_h { |entry| [ entry.name, entry.get_input_stream.read.force_encoding("UTF-8") ] }
    end
  end

  test "defaults to html format" do
    export = Blog::Export.create!(blog: @blog)
    assert export.html?
    assert_equal "HTML", export.display_format
  end

  test "can be created with markdown format" do
    export = Blog::Export.create!(blog: @blog, format: :markdown)
    assert export.markdown?
    assert_equal "Markdown", export.display_format
  end

  test "creates a zip file with blog contents" do
    export = Blog::Export.create!(blog: @blog)
    export.perform

    assert export.file.attached?
    assert_equal "application/zip", export.file.content_type
    assert_match(/joel_export_\d+\.zip/, export.file.filename.to_s)
  end

  test "exports notes to a file of their own, linked from the index" do
    @blog.notes.create!(text: "Fish & <b>chips</b>")

    html = exported_files(:html)
    assert_includes html["index.html"], %(<a href="_notes.html">Notes</a>)
    assert_includes html["_notes.html"], "Fish &amp; &lt;b&gt;chips&lt;/b&gt;"
    assert_operator html["_notes.html"].index("Fish"), :<, html["_notes.html"].index("coast road")

    markdown = exported_files(:markdown)
    assert_includes markdown["index.md"], "[Notes](_notes.md)"
    assert_includes markdown["_notes.md"], "Taking the coast road home"
  end

  test "exports notes after they have been turned off" do
    @blog.update!(notes_enabled: false)

    assert_includes exported_files(:html).keys, "_notes.html"
  end

  test "leaves notes out when there are none" do
    @blog.notes.destroy_all

    files = exported_files(:html)
    assert_not_includes files.keys, "_notes.html"
    assert_not_includes files["index.html"], "Notes"
  end

  test "html export creates html files and index" do
    setup_post_with_image
    export = Blog::Export.create!(blog: @blog, format: :html)

    Dir.mktmpdir do |dir|
      export.send(:export_posts, dir)

      # Check HTML index exists
      index_file = File.join(dir, "index.html")
      assert File.exist?(index_file)
      index_content = File.read(index_file)
      assert_includes index_content, "<title>#{@blog.display_name}</title>"
      assert_includes index_content, "<a href=\"#{@post.slug}.html\">"

      # Check HTML post exists
      html_file = File.join(dir, "#{@post.slug}.html")
      assert File.exist?(html_file)
      content = File.read(html_file)
      assert_includes content, "<title>Test Post</title>"
      assert_includes content, "<h1>Test Post</h1>"

      image_path = File.join(dir, "images", @post.slug, "test_image.jpg")
      assert File.exist?(image_path)
      assert_equal @image_data, File.read(image_path)
      assert_includes content, "images/#{@post.slug}/test_image.jpg"
    end
  end

  test "markdown export creates markdown files and index" do
    setup_post_with_image
    @post.update!(link_url: "https://example.com/article")
    export = Blog::Export.create!(blog: @blog, format: :markdown)

    Dir.mktmpdir do |dir|
      export.send(:export_posts, dir)

      # Check Markdown index exists
      index_file = File.join(dir, "index.md")
      assert File.exist?(index_file)
      index_content = File.read(index_file)
      assert_includes index_content, "# #{@blog.display_name}"
      assert_includes index_content, "[#{@post.title}](#{@post.slug}.md)"

      # Check Markdown post exists
      md_file = File.join(dir, "#{@post.slug}.md")
      assert File.exist?(md_file)
      content = File.read(md_file)
      assert_includes content, "title: \"Test Post\""
      assert_includes content, "link_url: https://example.com/article"
      assert_includes content, "# Test Post"

      image_path = File.join(dir, "images", @post.slug, "test_image.jpg")
      assert File.exist?(image_path)
      assert_equal @image_data, File.read(image_path)
      assert_includes content, "images/#{@post.slug}/test_image.jpg"
    end
  end

  test "markdown export keeps links inside figure captions" do
    html = <<~HTML
      <figure>
        <img src="doc.png">
        <figcaption>
          <span>Worksheet</span>
          <a href="doc.pdf">Download</a>
          <span>89.4 KB</span>
        </figcaption>
      </figure>
    HTML

    markdown = Blog::Export.new(blog: @blog).send(:html_to_markdown, html)

    assert_includes markdown, "_Worksheet [Download](doc.pdf) 89.4 KB_"
  end

  test "markdown export preserves code block language" do
    post = @blog.posts.new(title: "Code Test")
    post.content = ActionText::Content.new(<<~HTML)
      <pre data-language="ruby" data-highlight-language="ruby">def hello
  puts "world"
end</pre>
    HTML
    post.save!

    export = Blog::Export.create!(blog: @blog, format: :markdown)

    Dir.mktmpdir do |dir|
      export.send(:export_posts, dir)

      md_file = File.join(dir, "#{post.slug}.md")
      assert File.exist?(md_file)
      content = File.read(md_file)

      # Check that the code fence includes the language
      assert_includes content, "```ruby"
      assert_includes content, "def hello"
      assert_includes content, 'puts "world"'
    end
  end

  test "markdown export restores footnote syntax" do
    post = @blog.posts.new(title: "Footnote Test")
    post.content = ActionText::Content.new(<<~HTML)
      <p>Some text<sup data-footnote-ref="1" id="fnref-1"><a href="#fn-1">1</a></sup>.</p>
      <ol data-footnotes><li id="fn-1"><p>The note.</p></li></ol>
    HTML
    post.save!

    export = Blog::Export.create!(blog: @blog, format: :markdown)

    Dir.mktmpdir do |dir|
      export.send(:export_posts, dir)

      content = File.read(File.join(dir, "#{post.slug}.md"))

      assert_includes content, "Some text[^1]."
      assert_includes content, "[^1]: The note."
      assert_not_includes content, "<sup"
    end
  end

  test "markdown export includes approved comments and their replies" do
    post = posts(:one)
    export = Blog::Export.create!(blog: @blog, format: :markdown)

    Dir.mktmpdir do |dir|
      export.send(:export_posts, dir)

      content = File.read(File.join(dir, "#{post.slug}.md"))

      assert_includes content, "## Comments"
      assert_includes content, "**Sarah**"
      assert_includes content, "Great post, the bit about waiting resonated."
      assert_includes content, "**Joel** (Author)"
      assert_includes content, "in reply to Sarah"
      assert_not_includes content, "Does this work with a 35mm lens?"
    end
  end

  test "html export includes approved comments" do
    post = posts(:one)
    export = Blog::Export.create!(blog: @blog, format: :html)

    Dir.mktmpdir do |dir|
      export.send(:export_posts, dir)

      content = File.read(File.join(dir, "#{post.slug}.html"))

      assert_includes content, "<h2>Comments</h2>"
      assert_includes content, "Great post, the bit about waiting resonated."
      assert_not_includes content, "Does this work with a 35mm lens?"
    end
  end
end
