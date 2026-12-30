require "test_helper"

class EmailChangeRequestTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  test "generates a token on creation" do
    request = EmailChangeRequest.new(user: users(:joel), new_email: "new_email@example.com")
    request.save!

    assert_not_nil request.token_digest
  end

  test "sets expiration on creation" do
    request = EmailChangeRequest.new(user: users(:joel), new_email: "new_email@example.com")
    request.save!

    assert_not_nil request.expires_at
    assert_in_delta 1.day.from_now, request.expires_at, 5.seconds
  end

  test "validates email format" do
    request = EmailChangeRequest.new(user: users(:joel), new_email: "invalid-email")
    assert_not request.valid?
    assert_includes request.errors[:new_email], "is invalid"
  end

  test "active scope includes only non-expired requests" do
    expired_request = EmailChangeRequest.create!(
      user: users(:joel),
      new_email: "expired@example.com",
      expires_at: 2.days.ago
    )

    active_request = EmailChangeRequest.create!(
      user: users(:joel),
      new_email: "active@example.com"
    )

    assert_includes EmailChangeRequest.active, active_request
    assert_not_includes EmailChangeRequest.active, expired_request
  end

  test "pending scope includes only requests without accepted_at" do
    pending_request = EmailChangeRequest.create!(
      user: users(:joel),
      new_email: "pending@example.com"
    )

    accepted_request = EmailChangeRequest.create!(
      user: users(:joel),
      new_email: "accepted@example.com",
      accepted_at: Time.current
    )

    assert_includes EmailChangeRequest.pending, pending_request
    assert_not_includes EmailChangeRequest.pending, accepted_request
  end

  test "accept! marks the request as accepted" do
    request = EmailChangeRequest.create!(
      user: users(:joel),
      new_email: "to_accept@example.com"
    )

    assert_nil request.accepted_at
    request.accept!
    assert_not_nil request.accepted_at
  end

  test "accept! removes the user's login links, used or not" do
    user = users(:joel)
    user.access_requests.create!
    user.access_requests.create!(accepted_at: 1.minute.ago)

    EmailChangeRequest.create!(user: user, new_email: "to_accept@example.com").accept!

    assert_empty user.access_requests.reload
  end

  test "accept! tells the old address" do
    user = users(:joel)
    old_email = user.email
    request = EmailChangeRequest.create!(user: user, new_email: "to_accept@example.com")

    assert_enqueued_email_with EmailChangeMailer, :changed, params: { user: user, old_email: old_email, new_email: "to_accept@example.com" } do
      request.accept!
    end
  end

  test "accept! sends nothing when the account already has that email" do
    user = users(:joel)
    first, second = Array.new(2) { EmailChangeRequest.create!(user: user, new_email: "To_Accept@example.com") }
    first.accept!

    assert_no_enqueued_emails { second.accept! }
  end

  test "accept! sends nothing when the email can't be changed" do
    request = EmailChangeRequest.create!(user: users(:joel), new_email: "to_accept@example.com")
    users(:elliot).update!(email: "to_accept@example.com")

    assert_no_enqueued_emails do
      assert_raises(ActiveRecord::RecordInvalid) { request.accept! }
    end
  end

  test "validates new_email is not already taken by another user" do
    request = EmailChangeRequest.new(
      user: users(:joel),
      new_email: users(:elliot).email
    )

    assert_not request.valid?
    assert_includes request.errors[:base], "Email is already in use"
  end

  test "allows new_email if not taken by any user" do
    request = EmailChangeRequest.new(
      user: users(:joel),
      new_email: "unique@example.com"
    )

    assert request.valid?
  end
end
