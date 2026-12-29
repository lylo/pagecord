require "test_helper"

class Blog::NotesTest < ActiveSupport::TestCase
  test "accepts notes only with the switch on and the feature enabled" do
    blog = blogs(:joel)
    blog.user.update!(features: [ "notes" ])
    assert_not blog.accepts_notes?

    blog.update!(notes_enabled: true)
    assert blog.accepts_notes?

    blog.user.update!(features: [])
    assert_not blog.accepts_notes?
  end
end
