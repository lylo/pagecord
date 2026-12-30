module PasskeySecured
  extend ActiveSupport::Concern

  included do
    has_many :passkeys, dependent: :destroy

    # Adding a passkey uses the token up
    generates_token_for(:passkey_enrolment, expires_in: 1.hour) { passkeys.maximum(:id) }
  end

  def passkey_creation_options
    {
      rp: { id: Passkey.domain, name: "Pagecord" },
      user: { id: Base64.urlsafe_encode64(id.to_s, padding: false), name: email, displayName: email },
      pubKeyCredParams: [ { type: "public-key", alg: -7 } ],
      excludeCredentials: passkey_descriptors,
      authenticatorSelection: { residentKey: "preferred", userVerification: "required" }
    }
  end

  def passkey_request_options
    { rpId: Passkey.domain, allowCredentials: passkey_descriptors, userVerification: "required" }
  end

  def add_passkey(json, challenge:)
    credential = Passkey::Credential.new(json)

    if credential.made_for?(challenge)
      passkeys.create(external_id: credential.credential_id, public_key: credential.public_key, sign_count: credential.sign_count).persisted?
    end
  end

  def authenticate_passkey(json, challenge:)
    credential = Passkey::Credential.new(json)
    passkey = passkeys.find_by(external_id: credential.id)

    if passkey && credential.signed_for?(challenge, by: passkey.public_key, after: passkey.sign_count)
      passkey.update!(sign_count: credential.sign_count)
    end
  end

  private
    def passkey_descriptors
      passkeys.pluck(:external_id).map { |id| { type: "public-key", id: } }
    end
end
