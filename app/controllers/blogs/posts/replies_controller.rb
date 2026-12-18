class Blogs::Posts::RepliesController < Blogs::BaseController
  include SpamPrevention

  layout false

  rate_limit to: 10, within: 1.hour, only: [ :create ], name: "reply-create"
  rate_limit to: 20, within: 1.minute, only: [ :new ], name: "reply-new"

  skip_forgery_protection # Cached pages have no session cookie for CSRF verification

  before_action :load_post, :ensure_replies_accepted
  before_action :form_nonce_check, :form_token_check, only: [ :create ]

  def new
    @reply = @post.replies.new(subject: "Re: #{@post.display_title}")
  end

  def create
    @reply = @post.replies.new(reply_params)
    SendPostReplyJob.perform_later(@reply.id, request.ip, request.user_agent, request.referer) if @reply.save

    render :new, status: @reply.persisted? ? :ok : :unprocessable_entity
  end

  private

    def submitted_email
      params.dig(:reply, :email)
    end

    def reply_params
      params.require(:reply).permit(:name, :email, :subject, :message)
    end

    def load_post
      @post ||= @blog.posts.kept.published.released.with_rich_text_content.find_by!(token: params[:post_token])
    end

    def ensure_replies_accepted
      head :not_found unless @blog.accepts_replies?
    end

    def signed_form_record
      @post
    end

    def form_token_purpose
      :reply_form
    end

    def reject_submission
      render_notice t("comments.rejected"), status: :unprocessable_entity
    end

    # These two are usually a real person, so the form comes back with what
    # they wrote.
    def reject_turnstile
      render_notice t("comments.rejected"), status: :unprocessable_entity, keep_reply: true
    end

    def reject_stale_form
      render_notice t("email_form.stale_form_message"), status: :unprocessable_entity, keep_reply: true
    end

    def render_too_many_requests
      if request.get?
        head :too_many_requests
      else
        render_notice t("email_form.rate_limit_message"), status: :too_many_requests
      end
    end

    # The spam checks and rate limits run before load_post.
    def render_notice(notice, status:, keep_reply: false)
      load_post
      ensure_replies_accepted
      return if performed?

      @notice = notice
      @reply = @post.replies.new(reply_params) if keep_reply
      render :new, status: status
    end
end
