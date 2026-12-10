module SpamPrevention
  extend ActiveSupport::Concern

  include TurnstileHelper

  DEFAULT_MINIMUM_FORM_COMPLETION_TIME = 3.seconds
  FORM_NONCE_COOKIE = Rails.application.config.force_ssl ? "__Host-form_nonce" : "form_nonce"

  included do
    before_action :tor_exit_node_check, :form_complete_time_check, :honeypot_check, :suspicious_email_check,
                  :turnstile_check, only: [ :create ]
  end

  private

    # The email the visitor typed, for the suspicious email check. Override in
    # each controller; the concern can't know the form's param shape.
    def submitted_email
      nil
    end

    # Stands in for CSRF, which is skipped on cached pages. Controllers using one
    # declare `before_action :form_token_check` after their record is loaded.
    def signed_form_record
      nil
    end

    def form_token_purpose
      nil
    end

    def form_token_check
      record = signed_form_record
      return if record.nil?

      unless record.class.find_signed(params[:form_token], purpose: form_token_purpose) == record
        Rails.logger.warn "Form token / record mismatch. Request blocked."
        # Not reject_submission: a bad token is malformed, not a bot signal.
        head :unprocessable_entity
      end
    end

    # Override in controllers that need stricter timing (e.g., contact forms)
    def minimum_form_completion_time
      DEFAULT_MINIMUM_FORM_COMPLETION_TIME
    end

    # Override to say how a rejected submission responds.
    def reject_submission
      head :forbidden
    end

    # A failed challenge isn't the same as looking like a bot: it's usually a
    # real person who can retry. Override to say so.
    def reject_turnstile
      reject_submission
    end

    # The nonce is missing when the page's fetch failed or a tab outlived its
    # session, so the visitor is asked to reload. Override to say so.
    def reject_stale_form
      reject_submission
    end

    # Blog forms fetch the nonce when first used (FormNoncesController), which a
    # client posting fields scraped from the HTML never does. Blog form
    # controllers declare `before_action :form_nonce_check`.
    def form_nonce_check
      nonce = cookies[FORM_NONCE_COOKIE].to_s
      return if nonce.present? && ActiveSupport::SecurityUtils.secure_compare(nonce, session[:form_nonce].to_s)

      Rails.logger.warn "Form nonce missing. Request blocked."
      reject_stale_form
    end

    def tor_exit_node_check
      if TorExitNode.include?(request.ip)
        Rails.logger.warn "Tor exit node. Request blocked."
        reject_submission
      end
    end

    def honeypot_check
      if params[:email_confirmation].present?
        Rails.logger.warn "Honeypot field completed. Request blocked."
        reject_submission
      end
    end

    # The timestamp is signed and rendered into the form, so this is inert on
    # edge cached blog pages: a cached timestamp is always old enough to pass.
    # That's the surface Turnstile covers, and where no spam turns up. It does
    # the work on custom domains, which are never cached and can't use Turnstile.
    def form_complete_time_check
      timestamp = Rails.application.message_verifier(:spam_prevention).verified(params[:rendered_at])

      if timestamp.nil?
        Rails.logger.warn "Invalid or missing form token. Request blocked."
        return reject_submission
      end

      if (Time.current.to_i - timestamp) < minimum_form_completion_time
        Rails.logger.warn "Form completed too quickly. Request blocked."
        reject_submission
      end
    end

    def suspicious_email_check
      return if submitted_email.blank?

      if SuspiciousEmail.new(submitted_email).suspicious?
        Rails.logger.warn "Suspicious email blocked: #{submitted_email.to_s.squish}"
        reject_submission
      end
    end

    def turnstile_check
      return unless turnstile_enabled?
      return if Turnstile.verify?(params["cf-turnstile-response"], remote_ip: request.ip)

      Rails.logger.warn "Turnstile check failed. Request blocked."
      reject_turnstile
    end
end
