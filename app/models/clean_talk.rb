require "httparty"

class CleanTalk
  include HTTParty
  base_uri "https://moderate.cleantalk.org"
  default_timeout 5

  class NoVerdict < StandardError; end
  class Unavailable < StandardError; end

  # js_on is always 1: every caller is a blog form, which rejects a submission
  # without a form nonce, and a browser needs JavaScript to fetch one.
  def self.check_message(email:, nickname:, message:, ip: nil, page_url: nil, user_agent: nil, referrer: nil)
    body = {
      method_name: "check_message",
      auth_key: ENV["CLEANTALK_AUTH_KEY"],
      sender_email: email,
      sender_nickname: nickname,
      message: message,
      js_on: 1
    }

    # Comments deliberately collect no email address, so score on nickname and
    # message alone rather than sending a blank sender.
    body.delete(:sender_email) if email.blank?
    body[:sender_ip] = ip if ip

    sender_info = { page_url: page_url, REFFERRER: referrer.presence || page_url, USER_AGENT: user_agent }.compact
    body[:sender_info] = sender_info.to_json if sender_info.any?

    request(body)
  end

  # js_on is always 1: signup requires a Turnstile check, which needs JavaScript.
  def self.check_newuser(email:, ip:, user_agent:, referrer:)
    body = {
      method_name: "check_newuser",
      auth_key: ENV["CLEANTALK_AUTH_KEY"],
      sender_email: email,
      sender_ip: ip,
      sender_info: { REFFERRER: referrer, USER_AGENT: user_agent }.to_json,
      js_on: 1
    }

    response = request(body)
    raise NoVerdict unless response["account_status"] == 1

    response
  end

  def self.request(body)
    response = post("/api2.0", body: body.to_json, headers: { "Content-Type" => "application/json" })
    raise Unavailable, "CleanTalk responded #{response.code}" if response.server_error?

    JSON.parse(response.body)
  end
  private_class_method :request
end
