require "test_helper"

class EmailChangeMailerTest < ActionMailer::TestCase
  test "verify says to log in with the old address" do
    request = users(:joel).email_change_requests.create!(new_email: "new@example.com")
    email = EmailChangeMailer.with(email_change_request: request).verify

    assert_equal [ "new@example.com" ], email.to
    [ email.html_part, email.text_part ].each { |part| assert_includes part.decoded, "use your old email address" }
  end

  test "changed tells the old address where the account's email went" do
    email = EmailChangeMailer.with(user: users(:joel), old_email: "old@example.com", new_email: "new@example.com").changed

    assert_equal [ "old@example.com" ], email.to
    assert_equal [ "olly@pagecord.com" ], email.reply_to
    assert_equal "Your Pagecord email address was changed", email.subject

    [ email.html_part, email.text_part ].each do |part|
      assert_includes part.decoded, "@#{users(:joel).blog.subdomain}"
      assert_includes part.decoded, "new@example.com"
    end
  end
end
