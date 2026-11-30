class MarketingMailer < CloudflareMailer
  helper :routing

  default from: "Olly at Pagecord <hello@cfmail.pagecord.com>",
          reply_to: "Olly at Pagecord <olly@pagecord.com>"

  before_action :set_user_and_blog
  after_action :set_unsubscribe_headers, :skip_without_consent

  # Sent to users who signed up 1+ month ago but never completed onboarding
  # (still in "account_created" state). Triggered by SendUnengagedFollowUpEmailsJob.
  def onboarding_follow_up
    @preheader_text = "It only takes a minute to make your blog feel like yours."

    mail to: @user.email, subject: "Your Pagecord is waiting for you to make it yours"
  end

  # Sent to users who completed onboarding 1+ month ago but never published a post.
  # Triggered by SendUnengagedFollowUpEmailsJob.
  def no_content_follow_up
    @preheader_text = "Don't overthink it: an About page, a short post, anything at all."

    mail to: @user.email, subject: "Your Pagecord could use a first post"
  end

  private

    def set_user_and_blog
      @user = params[:user]
      @blog = @user.blog
      @unsubscribe_url = unsubscribe_url(@user.generate_token_for(:unsubscribe))
    end

    def set_unsubscribe_headers
      headers["List-Unsubscribe"] = "<#{@unsubscribe_url}>"
      headers["List-Unsubscribe-Post"] = "List-Unsubscribe=One-Click"
    end

    def skip_without_consent
      mail.perform_deliveries = false unless @user.marketing_consent?
    end
end
