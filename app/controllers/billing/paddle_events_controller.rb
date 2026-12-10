require "openssl"

module Billing
  class PaddleEventsController < ApplicationController
    skip_forgery_protection
    skip_before_action :authenticate, :domain_check

    PADDLE_CONFIG = Rails.application.config_for(:paddle)

    # Checkouts opened before the user token was added carry none. Remove once past.
    UNSIGNED_CHECKOUTS_UNTIL = Time.utc(2026, 12, 14)

    HANDLERS = {
      "subscription.created" => :subscription_created,
      "subscription.updated" => :subscription_updated,
      "subscription.canceled" => :subscription_canceled,
      "subscription.past_due" => :subscription_past_due,
      "transaction.completed" => :transaction_completed,
      "transaction.payment_failed" => :transaction_payment_failed
    }.freeze

    def create
      if verify_signature
        if for_another_product?
          BillingEventLog.record(:webhook_ignored, type: params[:event_type], customer: payload.customer_id, price: payload.price_ids.join(","))
        elsif @user = load_user
          process_event params[:event_type]
        else
          Rails.logger.warn("Unable to find user for Paddle #{params[:event_type]} (customer #{params.dig(:data, :customer_id)})")

          BillingEventLog.record(
            :webhook_unmatched,
            type: params[:event_type],
            customer: payload.customer_id,
            user: payload.user_id,
            blog: params.dig(:data, :custom_data, :blog_subdomain)
          )
        end
      else
        Rails.logger.error("Unable to verify Paddle request signature")
      end

      head :ok
    end

    private

      def verify_signature
        paddle_signature = request.headers["Paddle-Signature"]
        ts_part, h1_part = paddle_signature.to_s.split(";")
        var, ts = ts_part.to_s.split("=")
        var, h1 = h1_part.to_s.split("=")
        return false if ts.blank? || h1.blank?

        signed_payload = "#{ts}:#{request.raw_post}"

        key = PADDLE_CONFIG[:webhook_secret_key]
        data = signed_payload
        digest = OpenSSL::Digest.new("sha256")
        hmac = OpenSSL::HMAC.hexdigest(digest, key, data)

        ActiveSupport::SecurityUtils.secure_compare(hmac, h1)
      end

      def for_another_product?
        payload.price_ids.any? && payload.price_ids.none? { |price_id| Subscription.known_price?(price_id) }
      end

      def load_user
        if (user_id = payload.user_id).present? && checkout_signed?
          @user = User.find_by(id: user_id.to_i)
          @subscription = @user&.subscription
        end

        # Fall back to the customer when custom_data is missing or does not resolve,
        # rather than dropping the event and leaving the subscription stale.
        if @user.nil? && payload.customer_id.present?
          @subscription = Subscription.find_by(paddle_customer_id: payload.customer_id)
          @user = @subscription&.user
        end

        @user
      end

      # custom_data comes from the buyer's browser, so a new subscription is tied to a
      # user only by the token signed for them when the checkout was rendered.
      def checkout_signed?
        return true unless params[:event_type] == "subscription.created"
        return Time.current < UNSIGNED_CHECKOUTS_UNTIL if payload.user_token.blank?

        User.find_signed(payload.user_token, purpose: :checkout)&.id == payload.user_id.to_i
      end

      def process_event(event)
        PaddleEvent.create!(user: @user, payload: params)

        Rails.logger.info "Paddle #{event} for user #{@user.id}"

        if for_another_subscription?(event)
          Rails.logger.info "Ignoring Paddle #{event} for #{payload.subscription_id}: user #{@user.id} is on #{@subscription.paddle_subscription_id}"
          return
        end

        handler = HANDLERS[event]
        send(handler) if handler
      end

      def for_another_subscription?(event)
        event != "subscription.created" &&
          @subscription&.paddle_subscription_id.present? &&
          payload.subscription_id.present? &&
          payload.subscription_id != @subscription.paddle_subscription_id
      end

      def subscription_created
        plan = Subscription.plan_from_price_id(payload.price_id)
        @subscription = @user.subscription || Subscription.create!(user: @user, plan: plan)

        Rails.logger.info "New subscription #{@user.id} (subscription id: #{@subscription.id})"
        if @subscription.cancelled?
          Rails.logger.info "Subscription #{@subscription.id} was previously cancelled. Creating new subscription"

          # this is a re-activation of an existing subscription. delete and recreate
          @subscription.destroy!
          @subscription = Subscription.create!(user: @user, plan: plan)
          Rails.logger.info "New subscription #{@subscription.id} created for @#{@user.id}"
        end

        @subscription.update!(
          paddle_subscription_id: payload.subscription_id,
          paddle_customer_id: payload.customer_id,
          paddle_price_id: payload.price_id,
          unit_price: payload.unit_price,
          next_billed_at: Time.parse(payload.next_billed_at),
          plan: plan,
          paddle_status: payload.status
        )

        Subscription::RefreshUnitPriceJob.perform_later(@subscription)
        Subscription::SupporterWelcomeMailer.welcome(@subscription).deliver_later if @subscription.supporter?
      end

      def subscription_canceled
        cancelled_at = Time.parse(payload.canceled_at)

        Rails.logger.info "Subscription #{@subscription.id} cancelled at #{cancelled_at}"

        booked_earlier = @subscription.cancelled_at.present?

        # Paddle only sends this once the cancellation has taken effect, so access ends
        # now. Cancellations scheduled for the end of the term arrive as
        # subscription.updated with a scheduled_change and keep their billing period
        # until this event follows.
        @subscription.update!(cancelled_at: cancelled_at, next_billed_at: cancelled_at, paddle_status: payload.status)

        BillingEventLog.record(:cancel_effective, for_subscription: @subscription, started: payload.started_at&.to_date, booked_earlier: booked_earlier)
      end

      def subscription_updated
        Rails.logger.info "Subscription #{@subscription.id} updated"

        next_billed_at = @subscription.next_billed_at
        if payload.next_billed_at.present?
          next_billed_at = Time.parse(payload.next_billed_at)
        end

        new_price_id = payload.price_id
        new_plan = Subscription.plan_from_price_id(new_price_id)

        Rails.logger.info "Subscription next billed at updated to #{next_billed_at}, plan: #{new_plan}"
        updates = { paddle_price_id: new_price_id, next_billed_at: next_billed_at, plan: new_plan, paddle_status: payload.status }
        updates[:unit_price] = payload.unit_price if new_price_id != @subscription.paddle_price_id
        @subscription.update!(updates)

        Subscription::RefreshUnitPriceJob.perform_later(@subscription)
        notify_supporter_upgrade
        log_plan_change

        if (cancelling_at = payload.cancellation_scheduled_at)
          Rails.logger.info "Subscription is being cancelled"

          # The in-app cancellation form and account deletion both set this
          # before Paddle's webhook arrives.
          booked_earlier = @subscription.cancelled_at.present? || @user.discarded?

          @subscription.update!(cancelled_at: Time.parse(cancelling_at))

          BillingEventLog.record(
            :cancel_scheduled,
            for_subscription: @subscription,
            effective: @subscription.cancelled_at,
            started: payload.started_at&.to_date,
            source: "paddle",
            booked_earlier: booked_earlier
          )
        end
      end

      def subscription_past_due
        Rails.logger.info "Subscription past due"

        @subscription.update!(paddle_status: payload.status)

        BillingEventLog.record(:past_due, for_subscription: @subscription, for_user: @user)
      end

      def transaction_completed
        Rails.logger.info "Transaction completed. Updating next_billed_at"

        return if payload.origin == "subscription_payment_method_change"

        billing_period_ends_at = payload.billing_period_ends_at

        unless billing_period_ends_at.present?
          Rails.logger.error "No next_billed_at in transaction_completed event"
          raise "No next_billed_at in transaction_completed event for #{@user.id} (#{@user.blog.subdomain})"
        end

        if @subscription.present?
          next_billed_at = Time.parse(billing_period_ends_at)

          updates = { next_billed_at: next_billed_at }

          new_price_id = payload.changed_plan_price_id if payload.origin == "subscription_update"

          if new_price_id && new_price_id != @subscription.paddle_price_id
            updates[:paddle_price_id] = new_price_id
            updates[:plan] = Subscription.plan_from_price_id(new_price_id)
            updates[:unit_price] = payload.changed_plan_unit_price
            Rails.logger.info "Plan changed to #{updates[:plan]} (price_id: #{new_price_id})"
          end

          @subscription.update!(updates)

          Subscription::RefreshUnitPriceJob.perform_later(@subscription)
          notify_supporter_upgrade
          log_plan_change
          log_completed_transaction

          Rails.logger.info "Subscription #{@subscription.id} next billed on #{next_billed_at}"
        else
          raise "Subscription not found for transaction_completed event for #{@user.id} (#{@user.blog.subdomain})"
        end
      end

      def transaction_payment_failed
        Rails.logger.warn "Payment failed for user #{@user.id} (#{@user.blog.subdomain}) - Paddle Retain will retry automatically"

        BillingEventLog.record(:payment_failed, for_subscription: @subscription, for_user: @user, existing: @subscription.present?)
      end

      def log_completed_transaction
        case payload.origin
        when "web" then BillingEventLog.record(:subscription_started, for_subscription: @subscription, amount: payload.transaction_unit_price)
        when "subscription_recurring" then BillingEventLog.record(:renewal, for_subscription: @subscription, amount: payload.transaction_unit_price)
        end
      end

      # Like notify_supporter_upgrade: Paddle sends two webhooks for one plan
      # change, and only the first to arrive flips the plan.
      def log_plan_change
        return unless @subscription.saved_change_to_plan?

        BillingEventLog.record(
          :plan_changed,
          for_subscription: @subscription,
          from: @subscription.plan_before_last_save,
          from_amount: @subscription.unit_price_before_last_save
        )
      end

      # Fires only on the save that actually flips the plan to supporter, so the
      # two webhooks Paddle sends for a single plan change do not double-send.
      def notify_supporter_upgrade
        return unless @subscription.saved_change_to_plan? && @subscription.supporter?

        Subscription::SupporterWelcomeMailer.welcome(@subscription).deliver_later
      end

      def payload
        @payload ||= PaddlePayload.new(params[:data], params[:event_type])
      end
  end
end
