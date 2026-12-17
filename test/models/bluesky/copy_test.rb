require "test_helper"

class Bluesky::CopyTest < ActiveSupport::TestCase
  include BlueskyStubs

  setup do
    @blog = blogs(:joel)
  end

  test "a colour photo keeps its colours" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(Vips::Image.black(40, 40).new_from_image([ 200, 30, 60 ]).copy(interpretation: :srgb).write_to_buffer(".png")), filename: "red.png", content_type: "image/png")
    copy = copy_for(content: ActionText::Attachment.from_attachable(blob).to_html)

    picture = Vips::Image.new_from_buffer(copy.images.sole[:data], "")
    assert_equal 3, picture.bands
    assert_in_delta 200, picture.getpoint(5, 5).first, 3
  end

  test "a wide-gamut photo keeps its colours" do
    wide = Vips::Image.black(40, 40).new_from_image([ 255, 40, 40 ]).copy(interpretation: :srgb).cast(:uchar).icc_transform("p3")
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(wide.write_to_buffer(".png")), filename: "wide.png", content_type: "image/png")
    copy = copy_for(content: ActionText::Attachment.from_attachable(blob).to_html)

    red, green, = Vips::Image.new_from_buffer(copy.images.sole[:data], "").getpoint(5, 5)
    assert_in_delta 255, red, 4
    assert_in_delta 40, green, 6
  end

  test "a transparent picture is put on white" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(Vips::Image.black(40, 40).bandjoin([ 0, 0, 0 ]).copy(interpretation: :srgb).write_to_buffer(".png")), filename: "clear.png", content_type: "image/png")
    copy = copy_for(content: ActionText::Attachment.from_attachable(blob).to_html)

    assert_equal [ 255, 255, 255 ], Vips::Image.new_from_buffer(copy.images.sole[:data], "").getpoint(5, 5).map(&:round)
  end

  test "a titled post is shared as its title with a link card" do
    copy = copy_for(title: "A title", content: "Some words")

    assert_equal "A title", copy.text
    assert_equal "A title", copy.card[:title]
    assert_match "joel.", copy.card[:uri]
    assert_not copy.card.key?(:image)
  end

  test "a card takes its picture from the post's first image" do
    copy = copy_for(title: "Stars", content: ActionText::Attachment.from_attachable(uploaded_image).to_html)

    assert_empty copy.images
    assert_equal "image/jpeg", copy.card[:image][:content_type]
    assert_operator copy.card[:image][:data].bytesize, :<=, Bluesky::IMAGE_LIMIT
  end

  test "a short untitled post is shared whole, without a link card" do
    copy = copy_for(content: "Just a quick note")

    assert_equal "Just a quick note", copy.text
    assert_nil copy.card
  end

  test "a short untitled post keeps its paragraphs and links" do
    copy = copy_for(content: '<p>Reading <a href="https://example.com/essay">this essay</a> today.</p><p>Recommended.</p>')

    assert_equal "Reading this essay today.\n\nRecommended.", copy.text
    assert_equal [ { from: 8, to: 18, uri: "https://example.com/essay" } ], copy.links
    assert_nil copy.card
  end

  test "a link ends where the text does" do
    copy = copy_for(content: '<p>Go <a href="https://example.com">hére </a></p>')

    assert_equal "Go hére", copy.text
    assert_equal [ { from: 3, to: copy.text.bytesize, uri: "https://example.com" } ], copy.links
  end

  test "a link never reaches into the paragraph after it" do
    copy = copy_for(content: '<p>Go <a href="https://example.com">here<b> </b><i> </i> </a></p><p>était</p>')

    assert_equal "Go here\n\nétait", copy.text
    assert_equal [ { from: 3, to: 7, uri: "https://example.com" } ], copy.links
  end

  test "code keeps its line breaks" do
    copy = copy_for(content: "<pre>one\n  two</pre>")

    assert_equal "one\n  two", copy.text
  end

  test "an untitled photo post is shared as the photo, without a link card" do
    copy = copy_for(content: ActionText::Attachment.from_attachable(uploaded_image, alt: "The night sky").to_html)

    image = copy.images.sole
    assert_equal "", copy.text
    assert_equal "The night sky", image[:alt]
    assert_operator image[:data].bytesize, :<=, Bluesky::IMAGE_LIMIT
    assert_nil copy.card
  end

  test "a photo post with no words takes its text from the caption" do
    copy = copy_for(content: ActionText::Attachment.from_attachable(uploaded_image, caption: "Orion, last night").to_html)

    assert_equal "Orion, last night", copy.text
    assert_equal 1, copy.images.size
    assert_nil copy.card
  end

  test "a photo post with words of its own leaves the caption out" do
    copy = copy_for(content: "<p>Clear skies.</p>#{ActionText::Attachment.from_attachable(uploaded_image, caption: "Orion, last night").to_html}")

    assert_equal "Clear skies.", copy.text
  end

  test "an untitled post with more than photos links back to the post" do
    pdf = ActiveStorage::Blob.create_and_upload!(io: file_fixture("document.pdf").open, filename: "document.pdf", content_type: "application/pdf")
    copy = copy_for(content: "<p>The slides.</p>#{ActionText::Attachment.from_attachable(pdf).to_html}")

    assert_equal "The slides.", copy.text
    assert_empty copy.images
    assert copy.card
  end

  test "an untitled post whose photo can't be read links back to the post" do
    blob = uploaded_image
    copy = copy_for(content: ActionText::Attachment.from_attachable(blob).to_html)
    blob.service.delete(blob.key)

    assert_empty copy.images
    assert copy.card
  end

  test "a long untitled post is cut at a word with an ellipsis and a link card" do
    copy = copy_for(content: "word " * 100)

    assert_operator copy.text.length, :<=, 300
    assert copy.text.end_with?("word…")
    assert copy.card
  end

  test "a long title with no spaces is never cut inside an emoji" do
    copy = copy_for(title: "👨‍👩‍👧‍👦" * 60, content: "Family")

    assert_operator copy.text.length, :<=, 300
    assert_equal "👨‍👩‍👧‍👦", copy.text.grapheme_clusters[-2]
  end

  private
    def copy_for(**attributes)
      Bluesky::Copy.new(@blog.posts.create!(**attributes))
    end
end
