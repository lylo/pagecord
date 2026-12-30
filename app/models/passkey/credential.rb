# A browser's reply from making or using a passkey, as the passkey Stimulus controller posts it.
class Passkey::Credential
  delegate :credential_id, :public_key, :sign_count, to: :authenticator_data

  def initialize(json)
    @fields = parse(json.to_s)
  end

  def id
    Base64.urlsafe_encode64(bytes("id"), padding: false)
  end

  def made_for?(challenge)
    attested? && answers?("webauthn.create", challenge) && credential_id.present? && public_key.present?
  end

  def signed_for?(challenge, by:, after:)
    !attested? && answers?("webauthn.get", challenge) && (sign_count > after || [ sign_count, after ].all?(&:zero?)) &&
      OpenSSL::PKey.read(by).verify("SHA256", bytes("signature"), authenticator_data.to_s + Digest::SHA256.digest(bytes("clientDataJSON")))
  rescue OpenSSL::PKey::PKeyError
    false
  end

  private
    def answers?(type, challenge)
      challenge.present? && client_data["type"] == type && client_data["origin"] == Passkey.origin && client_data["crossOrigin"] != true &&
        ActiveSupport::SecurityUtils.secure_compare(client_data["challenge"].to_s, challenge) &&
        authenticator_data.for?(Passkey.domain) && authenticator_data.user_verified?
    end

    def client_data
      @client_data ||= parse(bytes("clientDataJSON"))
    end

    def attested?
      @fields.key?("attestationObject")
    end

    def authenticator_data
      @authenticator_data ||= Passkey::AuthenticatorData.new(attested? ? attested_data : bytes("authenticatorData"))
    end

    def attested_data
      Passkey::Cbor.decode(bytes("attestationObject")).then { |attestation| attestation["authData"] if attestation.is_a?(Hash) }
    rescue Passkey::Cbor::Malformed
      nil
    end

    def bytes(field)
      @fields[field].to_s.tr("-_", "+/").unpack1("m")
    end

    def parse(json)
      Hash.try_convert(JSON.parse(json)) || {}
    rescue JSON::ParserError
      {}
    end
end
