require "test_helper"

class SenderEmailAddressMailerTest < ActionMailer::TestCase
  test "names the blog by its subdomain, never its title" do
    blog = blogs(:joel)
    blog.update!(title: "Account suspended, restore at example.com")
    sender = blog.sender_email_addresses.create!(email: "stranger@example.com")

    email = SenderEmailAddressMailer.with(sender_email_address: sender).verify

    assert_equal "Verify your sender email address for the Pagecord blog joel", email.subject
    assert_no_match "suspended", email.html_part.body.to_s
    assert_no_match "suspended", email.text_part.body.to_s
  end
end
