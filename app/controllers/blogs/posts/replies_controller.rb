class Blogs::Posts::RepliesController < Blogs::BaseController
  include SpamPrevention

  rate_limit to: 10, within: 1.hour, only: [ :create ], name: "reply-create"
  rate_limit to: 20, within: 1.minute, only: [ :new ], name: "reply-new"

  skip_forgery_protection # Cached pages have no session cookie for CSRF verification

  before_action :load_post
  before_action :form_nonce_check, :form_token_check, only: [ :create ]

  def new
    redirect_to view_context.post_path(@post) and return unless @blog.accepts_replies?

    @reply = @post.replies.new(subject: "Re: #{@post.display_title}")

    @form_token = @post.signed_id(purpose: :reply_form)
  end

  def create
    redirect_to view_context.post_path(@post) and return unless @blog.accepts_replies?

    @reply = @post.replies.new(reply_params)

    if @reply.save
      SendPostReplyJob.perform_later(@reply.id, request.ip, request.user_agent, request.referer)

      redirect_to sent_post_replies_path(@post)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def sent
  end

  private

    def submitted_email
      params.dig(:reply, :email)
    end

    def reply_params
      params.require(:reply).permit(:name, :email, :subject, :message)
    end

    def load_post
      @post = @blog.posts.kept.published.released.with_rich_text_content.includes(blog: :avatar_attachment).find_by!(token: params[:post_token])
    end

    def signed_form_record
      @post
    end

    def form_token_purpose
      :reply_form
    end
end
