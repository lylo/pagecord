require "httparty"

class PaddleApi
  class Error < StandardError; end

  def get_subscription(id, include: nil)
    checked { get "subscriptions/#{id}#{"?include=#{include}" if include}" }
  end

  def cancel_subscription(id, effective_from:)
    checked { post "subscriptions/#{id}/cancel", { effective_from: effective_from }.to_json }
  end

  def update_subscription_items(subscription_id, price_id, proration_billing_mode: "prorated_immediately")
    patch "subscriptions/#{subscription_id}", {
      items: [ { price_id: price_id, quantity: 1 } ],
      proration_billing_mode: proration_billing_mode
    }.to_json
  end

  def resume_subscription(subscription_id)
    patch "subscriptions/#{subscription_id}", { scheduled_change: nil }.to_json
  end

  def get_update_payment_method_transaction(subscription_id)
    get "subscriptions/#{subscription_id}/update-payment-method-transaction"
  end

  def create_customer_portal_session(customer_id, subscription_ids = [])
    post "customers/#{customer_id}/portal-sessions", { subscription_ids: subscription_ids }.to_json
  end

  def get_discount(id)
    get "discounts/#{id}"
  end

  def get(path)
    response = HTTParty.get("#{PADDLE_CONFIG[:base_url]}/#{path}", headers: headers, timeout: TIMEOUT)
    JSON.parse(response.body)
  end

  def post(path, body)
    response = HTTParty.post("#{PADDLE_CONFIG[:base_url]}/#{path}", body: body, headers: headers, timeout: TIMEOUT)
    JSON.parse(response.body)
  end

  def patch(path, body)
    HTTParty.patch("#{PADDLE_CONFIG[:base_url]}/#{path}", body: body, headers: headers)
  end

  private

    PADDLE_CONFIG = Rails.application.config_for(:paddle)

    # patch has no timeout: a plan change charges the card inside the call and takes several seconds.
    TIMEOUT = 5

    def checked
      response = yield
      raise Error, "#{response.dig("error", "code")}: #{response.dig("error", "detail")}" if response["error"]

      response
    rescue JSON::ParserError, Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => error
      raise Error, error.message
    end

    def headers
      {
        "Authorization" => "Bearer #{PADDLE_CONFIG[:api_key]}",
        "Content-Type" => "application/json"
      }
    end
end
