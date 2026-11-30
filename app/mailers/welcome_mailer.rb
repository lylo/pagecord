class WelcomeMailer < CloudflareMailer
  helper :routing

  default from: "Olly at Pagecord <hello@cfmail.pagecord.com>",
          reply_to: "Olly at Pagecord <olly@pagecord.com>"

  before_action :set_user_and_blog

  # Sent immediately after a user completes signup (via AccessRequests::VerificationsController).
  def welcome_email
    @preheader_text = "Pick a theme, add a Home or About page, then publish your first post."

    mail to: @user.email, subject: "Your Pagecord is live! Time to make it your own"
  end

  private

    def set_user_and_blog
      @user = params[:user]
      @blog = @user.blog
    end
end
