class Blogs::ContactMessagesController < Blogs::BaseController
  include SpamPrevention

  rate_limit to: 5, within: 1.hour, only: [ :create ], with: :rate_limit_reached

  skip_forgery_protection # Cached pages have no session cookie for CSRF verification
  before_action :form_nonce_check

  def create
    return head(:unprocessable_entity) unless @blog.contactable?

    @contact_message = @blog.contact_messages.new(contact_message_params)

    if @contact_message.save
      SendContactMessageJob.perform_later(@contact_message.id, request.ip, request.user_agent, request.referer)
      @message = I18n.t("email_form.success_message")
    else
      @message = I18n.t("email_form.error_message")
    end

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to blog_posts_path, notice: @message }
    end
  end

  private

    def rate_limit_reached
      @message = I18n.t("email_form.rate_limit_message")
      respond_with_message
    end

    def reject_stale_form
      @message = I18n.t("email_form.stale_form_message")
      respond_with_message
    end

    def respond_with_message
      respond_to do |format|
        format.turbo_stream { render :create }
        format.html { redirect_to blog_posts_path, alert: @message }
      end
    end

    def submitted_email
      params.dig(:contact_message, :email)
    end

    def minimum_form_completion_time
      7.seconds
    end

    def contact_message_params
      params.require(:contact_message).permit(:name, :email, :message)
    end
end
