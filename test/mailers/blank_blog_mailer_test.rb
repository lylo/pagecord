require "test_helper"

class BlankBlogMailerTest < ActionMailer::TestCase
  test "names the blog and the last day to write something" do
    email = BlankBlogMailer.with(user: users(:unengaged), last_day: Date.new(2027, 7, 8)).removal_warning

    assert_equal [ "unengaged@example.com" ], email.to
    assert_equal "Your empty Pagecord blog (@unengaged) will be deleted soon", email.subject
    [ email.html_part, email.text_part ].each do |part|
      assert_match "unengaged.", part.body.to_s
      assert_match "Thursday 8 July", part.body.to_s
    end
  end

  test "goes to people who have not agreed to marketing, with no unsubscribe" do
    email = BlankBlogMailer.with(user: users(:unengaged), last_day: Date.current).removal_warning

    assert_not users(:unengaged).marketing_consent?
    assert_emails(1) { email.deliver_now }
    assert_nil email.header["List-Unsubscribe"]
  end
end
