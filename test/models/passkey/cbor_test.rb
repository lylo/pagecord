require "test_helper"

class Passkey::CborTest < ActiveSupport::TestCase
  test "reads numbers, strings, lists and maps" do
    decoded = Passkey::Cbor.decode("\xA2\x61a\x83\x01\x26\x41\xFF\x19\x01\xF4\x62\xC3\xA9".b)

    assert_equal({ "a" => [ 1, -7, "\xFF".b ], 500 => "é" }, decoded)
  end

  test "reads the first item and leaves what follows" do
    assert_equal 1, Passkey::Cbor.decode("\x01\xFF\xFF".b)
  end

  test "refuses what passkeys don't send" do
    cut_short, longer_than_input, too_deep, a_boolean, without_a_length = "\x19\x01", "\x9B" + "\xFF" * 8, "\x81" * 100_000, "\xF5", "\x9F\x01\xFF"

    [ "", cut_short, longer_than_input, too_deep, a_boolean, without_a_length ].each do |bytes|
      assert_raises(Passkey::Cbor::Malformed) { Passkey::Cbor.decode(bytes.b) }
    end
  end
end
