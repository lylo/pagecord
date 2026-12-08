module SpamCheckable
  extend ActiveSupport::Concern

  # A CleanTalk call with a five second timeout, despite the shape. Background
  # jobs only. Including models supply spam_check_url, and email if they have one.
  def spam?(ip: nil, user_agent: nil, referrer: nil)
    detector = MessageSpamDetector.new(name: name, email: email, message: message, ip: ip, page_url: spam_check_url, user_agent: user_agent, referrer: referrer)
    detector.detect

    Rails.logger.info("[#{self.class.name}] Spam check: #{detector.result.status} - #{detector.result.reason}")

    detector.spam?
  rescue => e
    Rails.logger.error("[#{self.class.name}] Spam check failed: #{e.message}")
    false
  end
end
