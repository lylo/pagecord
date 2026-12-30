# Reads the part of CBOR, a binary JSON, that passkeys use: whole numbers, strings, lists and maps.
class Passkey::Cbor
  Malformed = Class.new(StandardError)

  MAX_DEPTH = 8
  LENGTH_FORMATS = %w[ C n N Q> ]

  def self.decode(bytes)
    new(bytes).read
  end

  def initialize(bytes)
    @io = StringIO.new(bytes.to_s.b)
  end

  def read(depth = 0)
    raise Malformed if depth > MAX_DEPTH

    type, size = take(1).unpack1("C").divmod(32)
    size = take(2**(size - 24)).unpack1(LENGTH_FORMATS.fetch(size - 24) { raise Malformed }) if size > 23
    raise Malformed if type > 1 && size > @io.size - @io.pos

    case type
    when 0 then size
    when 1 then -1 - size
    when 2 then take(size)
    when 3 then take(size).force_encoding("UTF-8")
    when 4 then Array.new(size) { read(depth + 1) }
    when 5 then Array.new(size) { [ read(depth + 1), read(depth + 1) ] }.to_h
    else raise Malformed
    end
  end

  private
    def take(length)
      @io.read(length).tap { |bytes| raise Malformed unless bytes&.bytesize == length }
    end
end
