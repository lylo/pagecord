# A random value for the browser's passkey to sign, kept in the session and good for one use within five minutes.
class Passkey::Challenge
  LIFETIME = 5.minutes

  def initialize(session)
    @session = session
  end

  def issue
    SecureRandom.urlsafe_base64(32).tap { |value| @session[:passkey_challenge] = [ value, Time.current.to_i ] }
  end

  def take
    value, issued_at = @session.delete(:passkey_challenge)
    value if issued_at.to_i > LIFETIME.ago.to_i
  end
end
