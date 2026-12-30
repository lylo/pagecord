# Admin access opened with a passkey, timed from a stamp in the signed-in session.
class AdminSession
  DURATION = 12.hours

  def initialize(session)
    @session = session
  end

  def start
    @session[:admin_session_started_at] = Time.current.to_i
  end

  def active?
    @session[:admin_session_started_at].to_i > DURATION.ago.to_i
  end
end
