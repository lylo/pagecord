module PasskeyTest
  extend ActiveSupport::Concern

  def login_as_admin(user)
    login_as user
    open_admin_as user
  end

  def open_admin_as(user, passkey: fake_passkey, **params)
    add_passkey_to user, passkey: passkey if user.passkeys.none?

    post admin_session_path, params: { credential: passkey.get(challenge: passkey_challenge), **params }
  end

  def add_passkey_to(user, passkey: fake_passkey)
    challenge = SecureRandom.urlsafe_base64(32)

    user.add_passkey(passkey.create(challenge:), challenge:)
  end

  def passkey_challenge
    post admin_passkey_challenge_path
    response.parsed_body["challenge"]
  end

  def fake_passkey
    @fake_passkey ||= FakePasskey.new
  end
end
