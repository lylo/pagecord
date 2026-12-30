require "test_helper"

class Passkey::CredentialTest < ActiveSupport::TestCase
  setup do
    @passkey = FakePasskey.new
    @public_key = credential(@passkey.create(challenge: "made")).public_key
  end

  test "accepts a new passkey made for the challenge" do
    reply = @passkey.create(challenge: "made")

    assert credential(reply).made_for?("made")
    assert_equal credential(reply).id, credential(reply).credential_id
    assert_not credential(reply).made_for?("another")
  end

  test "accepts a passkey's signature for the challenge" do
    reply = @passkey.get(challenge: "used")

    assert credential(reply).signed_for?("used", by: @public_key, after: 0)
    assert_not credential(reply).signed_for?("another", by: @public_key, after: 0)
    assert_not credential(reply).signed_for?(nil, by: @public_key, after: 0)
  end

  test "refuses a reply made for another site" do
    assert_not credential(@passkey.create(challenge: "made", domain: "example.org")).made_for?("made")
    assert_not credential(@passkey.get(challenge: "used", domain: "example.org")).signed_for?("used", by: @public_key, after: 0)
  end

  test "refuses a reply from a page framed by another site" do
    reply = rewrite(@passkey.create(challenge: "made"), "clientDataJSON") { |json| json.sub('"crossOrigin":false', '"crossOrigin":true') }

    assert_not credential(reply).made_for?("made")
  end

  test "refuses a reply of the other type" do
    reply = rewrite(@passkey.create(challenge: "made"), "clientDataJSON") { |json| json.sub("webauthn.create", "webauthn.get") }

    assert_not credential(reply).made_for?("made")
    assert_not credential(@passkey.create(challenge: "used")).signed_for?("used", by: @public_key, after: 0)
  end

  test "refuses a reply made without the user there or without checking who they are" do
    assert_not credential(@passkey.get(challenge: "used", user_present: false)).signed_for?("used", by: @public_key, after: 0)
    assert_not credential(@passkey.get(challenge: "used", user_verified: false)).signed_for?("used", by: @public_key, after: 0)
    assert_not credential(@passkey.create(challenge: "made", user_verified: false)).made_for?("made")
  end

  test "refuses another passkey's signature" do
    assert_not credential(FakePasskey.new.get(challenge: "used")).signed_for?("used", by: @public_key, after: 0)
  end

  test "refuses a reply changed after it was signed" do
    reply = rewrite(@passkey.get(challenge: "used", sign_count: 1), "authenticatorData") { |data| data.sub(/\x01\z/n, "\x09".b) }

    assert_equal 9, credential(reply).sign_count
    assert_not credential(reply).signed_for?("used", by: @public_key, after: 0)
  end

  test "refuses a new passkey whose key isn't a point on the curve" do
    reply = rewrite(@passkey.create(challenge: "made"), "attestationObject") { |attestation| attestation[0...-1] + (attestation[-1].ord ^ 1).chr }

    assert_nil credential(reply).public_key
    assert_not credential(reply).made_for?("made")
  end

  test "refuses a new passkey whose key isn't for P-256 signatures" do
    reply = rewrite(@passkey.create(challenge: "made"), "attestationObject") { |attestation| attestation.sub("\xA5\x01\x02\x03\x26".b, "\xA5\x01\x02\x03\x27".b) }

    assert_nil credential(reply).public_key
  end

  test "refuses a new passkey whose key is the wrong length" do
    attested = attested_data(@passkey.create(challenge: "made"))
    longer = attested.sub("\x22\x58\x20".b, "\x22\x58\x21".b) + "\x00".b

    assert Passkey::AuthenticatorData.new(attested).public_key
    assert_nil Passkey::AuthenticatorData.new(longer).public_key
  end

  test "a new passkey's id can be 1,023 bytes and no longer" do
    longest, too_long = FakePasskey.new(id: "i" * 1023), FakePasskey.new(id: "i" * 1024)

    assert credential(longest.create(challenge: "made")).made_for?("made")
    assert_not credential(too_long.create(challenge: "made")).made_for?("made")
  end

  test "refuses a new passkey sent the way a signature is, and a signature sent the way a new passkey is" do
    made, used = JSON.parse(@passkey.create(challenge: "made")), JSON.parse(@passkey.get(challenge: "used"))
    attested = Base64.urlsafe_encode64(attested_data(made.to_json), padding: false)

    as_signature = made.except("attestationObject").merge("authenticatorData" => attested)
    signed = Base64.urlsafe_decode64(used["authenticatorData"])
    wrapped = "\xA1\x68authData\x58".b + [ signed.bytesize ].pack("C") + signed
    as_new = used.merge("attestationObject" => Base64.urlsafe_encode64(wrapped, padding: false))

    assert_not credential(as_signature.to_json).made_for?("made")
    assert_not credential(as_new.to_json).signed_for?("used", by: @public_key, after: 0)
  end

  test "refuses a new passkey whose attestation can't be read" do
    [ "", "\x81\x81\x81", "\x81\x01", "\xA1\x68authData\x05", "\xA1\x68authData\x43abc" ].each do |attestation|
      reply = rewrite(@passkey.create(challenge: "made"), "attestationObject") { attestation.b }

      assert_not credential(reply).made_for?("made")
    end
  end

  test "refuses a signature that can't be read" do
    reply = @passkey.get(challenge: "used")
    unreadable = [ rewrite(reply, "signature") { "junk" }, rewrite(reply, "signature") { "" }, rewrite(reply, "authenticatorData") { "short" } ]

    unreadable.each do |changed|
      assert_not credential(changed).signed_for?("used", by: @public_key, after: 0)
    end
    assert_not credential(reply).signed_for?("used", by: "not a key", after: 0)
  end

  test "refuses what isn't a reply at all" do
    wrong_types = { id: [ 1 ], clientDataJSON: [], attestationObject: 7, authenticatorData: {}, signature: nil }.to_json

    [ nil, "", "not json", "null", "[]", "5", wrong_types ].each do |junk|
      assert_kind_of String, credential(junk).id
      assert_not credential(junk).made_for?("made")
      assert_not credential(junk).signed_for?("used", by: @public_key, after: 0)
    end
  end

  test "a count of uses has to go up, unless the passkey doesn't count" do
    assert credential(@passkey.get(challenge: "used", sign_count: 6)).signed_for?("used", by: @public_key, after: 5)
    assert_not credential(@passkey.get(challenge: "used", sign_count: 5)).signed_for?("used", by: @public_key, after: 5)
    assert_not credential(@passkey.get(challenge: "used", sign_count: 0)).signed_for?("used", by: @public_key, after: 5)
  end

  private
    def credential(reply)
      Passkey::Credential.new(reply)
    end

    def attested_data(reply)
      Passkey::Cbor.decode(Base64.urlsafe_decode64(JSON.parse(reply)["attestationObject"]))["authData"]
    end

    def rewrite(reply, field)
      fields = JSON.parse(reply)
      fields[field] = Base64.urlsafe_encode64(yield(Base64.urlsafe_decode64(fields[field])), padding: false)
      fields.to_json
    end
end
