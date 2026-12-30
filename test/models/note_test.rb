require "test_helper"

class NoteTest < ActiveSupport::TestCase
  setup do
    @blog = blogs(:joel)
  end

  test "gets a short address" do
    assert_match(/\A\h{8}\z/, blogs(:joel).notes.create!(text: "Kettle on").token)
  end

  test "text is one line of up to 280 characters" do
    note = @blog.notes.create!(text: "  Two\n\nlines  ")

    assert_equal "Two lines", note.text
    assert @blog.notes.new(text: "🌊" * 280).valid?
    assert_not @blog.notes.new(text: "a" * 281).valid?
    assert_not @blog.notes.new(text: " \n ").valid?
  end

  test "display title is the words without links" do
    assert_equal "Low tide", @blog.notes.new(text: "Low tide https://example.com/tide.jpg").display_title
    assert_equal "Untitled", @blog.notes.new(text: "https://example.com/tide.jpg").display_title
  end

  test "text can be changed for an hour" do
    note = notes(:latest)

    assert note.update(text: "Still eating chips")

    travel_to note.created_at + 61.minutes do
      assert_not note.update(text: "No more chips")
      assert_includes note.errors[:text], "can only be edited for an hour after posting"
    end
  end

  test "posting, editing and deleting touch the blog" do
    assert_changes -> { @blog.reload.updated_at } do
      @blog.notes.create!(text: "Hello")
    end
    assert_changes -> { @blog.reload.updated_at } do
      notes(:latest).update!(text: "Hello again")
    end
    assert_changes -> { @blog.reload.updated_at } do
      notes(:latest).destroy!
    end
  end

  test "deleting a blog deletes its notes" do
    assert_difference -> { Note.count }, -2 do
      @blog.destroy!
    end
  end
end
