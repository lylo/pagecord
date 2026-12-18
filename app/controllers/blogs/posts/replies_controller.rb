class Blogs::Posts::RepliesController < Blogs::BaseController
  include SpamPrevention

  layout false

  rate_limit to: 10, within: 1.hour, only: [ :create ], name: "reply-create"
  rate_limit to: 20, within: 1.minute, only: [ :new ], name: "reply-new"

  skip_forgery_protection # Cached pages have no session cookie for CSRF verification

  before_action :load_post, :ensure_replies_accepted
  before_action :form_nonce_check, :form_token_check, only: [ :create ]

  def new
    return redirect_to helpers.post_path(@post) unless turbo_frame_request?

    @reply = @post.replies.new(subject: "Re: #{@post.display_title}")
  end

  def create
    @reply = @post.replies.new(reply_params)
    SendPostReplyJob.perform_later(@reply.id, request.ip, request.user_agent, request.referer) if @reply.save

    render :new, status: @reply.persisted? ? :ok : :unprocessable_entity
  end

  private

    def submitted_email
      reply_params[:email]
    end

    def reply_params
      params.expect(reply: [ :name, :email, :subject, :message ])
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

    def render_too_many_requests
      if request.post?
        render_notice t("email_form.rate_limit_message"), status: :too_many_requests
      else
        head :too_many_requests
      end
    end

    # The spam checks and rate limits run before load_post.
    def render_notice(notice, status:)
      load_post
      ensure_replies_accepted
      return if performed?

      @notice = notice
      @reply = @post.replies.new(reply_params)
      render :new, status: status
    end
end
