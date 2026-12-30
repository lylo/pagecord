class FakePasskey
  ORIGIN = "http://example.com"

  def initialize(id: SecureRandom.random_bytes(16))
    @key = OpenSSL::PKey::EC.generate("prime256v1")
    @id = id
  end

  def create(challenge:, origin: ORIGIN, **authenticator)
    attestation = { "fmt" => "none", "attStmt" => {}, "authData" => authenticator_data(credential: true, **authenticator) }

    reply client_data("webauthn.create", challenge, origin), attestationObject: cbor(attestation)
  end

  def get(challenge:, origin: ORIGIN, **authenticator)
    client_data = client_data("webauthn.get", challenge, origin)
    authenticator_data = authenticator_data(**authenticator)
    signature = @key.sign("SHA256", authenticator_data + Digest::SHA256.digest(client_data))

    reply client_data, authenticatorData: authenticator_data, signature:
  end

  private
    def reply(client_data, **parts)
      { id: @id, clientDataJSON: client_data, **parts }.transform_values { |bytes| Base64.urlsafe_encode64(bytes, padding: false) }.to_json
    end

    def client_data(type, challenge, origin)
      { type:, challenge:, origin:, crossOrigin: false }.to_json
    end

    def authenticator_data(domain: "example.com", user_present: true, user_verified: true, sign_count: 0, credential: false)
      flags = (user_present ? 0x01 : 0) | (user_verified ? 0x04 : 0) | (credential ? 0x40 : 0)
      data = [ Digest::SHA256.digest(domain), flags, sign_count ].pack("a32CN")

      credential ? data + [ "", @id.bytesize, @id ].pack("a16na*") + cbor(public_key) : data
    end

    def public_key
      x, y = @key.public_key.to_octet_string(:uncompressed).unpack("x a32 a32")

      { 1 => 2, 3 => -7, -1 => 1, -2 => x, -3 => y }
    end

    def cbor(value)
      case value
      when Integer then value.negative? ? cbor_head(1, -1 - value) : cbor_head(0, value)
      when String then cbor_head(value.encoding == Encoding::BINARY ? 2 : 3, value.bytesize) + value.b
      when Hash then cbor_head(5, value.size) + value.flat_map { |pair| pair.map { |item| cbor(item) } }.join
      else raise ArgumentError, "can't encode #{value.inspect}"
      end
    end

    def cbor_head(type, size)
      if size < 24 then [ type << 5 | size ].pack("C")
      elsif size < 256 then [ type << 5 | 24, size ].pack("CC")
      else [ type << 5 | 25, size ].pack("Cn")
      end
    end
end
