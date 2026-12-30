require "test_helper"

class SignedGlobalIdTest < ActiveSupport::TestCase
  PREVIOUS_SECRET = "previous" * 16

  setup do
    @original_verifier = SignedGlobalID.verifier
    @original_secret = ENV["PREVIOUS_SECRET_KEY_BASE"]

    SignedGlobalID.verifier = verifier_for(PREVIOUS_SECRET)
    @old_sgid = posts(:one).to_sgid(for: "attachable", expires_in: nil).to_s
    SignedGlobalID.verifier = verifier_for(Rails.application.secret_key_base)
  end

  teardown do
    SignedGlobalID.verifier = @original_verifier
    ENV["PREVIOUS_SECRET_KEY_BASE"] = @original_secret
  end

  test "attachments signed with the previous secret resolve when it is set" do
    load_initializer previous_secret: PREVIOUS_SECRET

    assert_equal posts(:one), GlobalID::Locator.locate_signed(@old_sgid, for: "attachable")
  end

  test "new attachments are signed with the current secret" do
    load_initializer previous_secret: PREVIOUS_SECRET
    new_sgid = posts(:one).to_sgid(for: "attachable", expires_in: nil).to_s

    SignedGlobalID.verifier = verifier_for(Rails.application.secret_key_base)
    assert_equal posts(:one), GlobalID::Locator.locate_signed(new_sgid, for: "attachable")
  end

  test "only the current secret is accepted when no previous secret is set" do
    [ nil, "" ].each do |unset|
      load_initializer previous_secret: unset

      assert_nil GlobalID::Locator.locate_signed(@old_sgid, for: "attachable")
    end
  end

  private

    def load_initializer(previous_secret:)
      ENV["PREVIOUS_SECRET_KEY_BASE"] = previous_secret
      load Rails.root.join("config/initializers/signed_global_id.rb")
    end

    def verifier_for(secret)
      GlobalID::Verifier.new(Rails.application.key_generator(secret).generate_key("signed_global_ids"))
    end
end
