# The part of a passkey's reply that its authenticator wrote: the site, whether it checked who the user is, a count of uses and, for a new passkey, its id and public key.
class Passkey::AuthenticatorData
  USER_PRESENT, USER_VERIFIED, CREDENTIAL_INCLUDED = 0x01, 0x04, 0x40
  CREDENTIAL_OFFSET = 55
  ID_LENGTHS = 1..1023
  P256_SIGNING_KEY = [ 2, -7, 1 ]

  def initialize(bytes)
    @bytes = bytes.to_s.b
    @site, @flags, @sign_count, _model, @id_length = @bytes.unpack("a32 C N a16 n")
  end

  def to_s
    @bytes
  end

  def for?(domain)
    @site == Digest::SHA256.digest(domain)
  end

  def user_verified?
    flag?(USER_PRESENT) && flag?(USER_VERIFIED)
  end

  def sign_count
    @sign_count.to_i
  end

  def credential_id
    Base64.urlsafe_encode64(@bytes[CREDENTIAL_OFFSET, @id_length].to_s, padding: false) if credential?
  end

  def public_key
    key = Passkey::Cbor.decode(@bytes[CREDENTIAL_OFFSET + @id_length..]) if credential?
    *kind, x, y = key.values_at(1, 3, -1, -2, -3) if key.is_a?(Hash)

    if kind == P256_SIGNING_KEY && [ x, y ].all? { |coordinate| coordinate.try(:bytesize) == 32 }
      curve = OpenSSL::ASN1::Sequence([ OpenSSL::ASN1::ObjectId("id-ecPublicKey"), OpenSSL::ASN1::ObjectId("prime256v1") ])
      point = OpenSSL::ASN1::BitString([ 4, x, y ].pack("Ca32a32"))

      OpenSSL::PKey.read(OpenSSL::ASN1::Sequence([ curve, point ]).to_der).public_to_pem
    end
  rescue Passkey::Cbor::Malformed, OpenSSL::PKey::PKeyError
    nil
  end

  private
    def credential?
      flag?(CREDENTIAL_INCLUDED) && ID_LENGTHS.cover?(@id_length)
    end

    def flag?(flag)
      @flags.to_i.anybits?(flag)
    end
end
