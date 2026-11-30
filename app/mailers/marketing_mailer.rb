class MarketingMailer < CloudflareMailer
  helper :routing

  default from: "Olly at Pagecord <hello@cfmail.pagecord.com>",
          reply_to: "Olly at Pagecord <olly@pagecord.com>"

  before_action :set_user_and_blog
  after_action :set_unsubscribe_headers, :skip_without_consent

  def writing_nudge
    @first_post = @blog.posts.kept.published.none?
    @has_pages = @blog.pages.kept.exists?
    @preheader_text = @first_post ? "It doesn't need to be long." : "A few ideas for your second post."

    mail to: @user.email, subject: @first_post ? "Ideas for your first post" : "What to write next"
  end

  private

    def set_user_and_blog
      @user = params[:user]
      @blog = @user.blog
      @unsubscribe_url = marketing_email_unsubscribe_url(@user.generate_token_for(:marketing_email_unsubscribe))
    end

    def set_unsubscribe_headers
      headers["List-Unsubscribe"] = "<#{@unsubscribe_url}>"
      headers["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"
    end

    def skip_without_consent
      mail.perform_deliveries = false unless @user.marketing_consent?
    end
end
