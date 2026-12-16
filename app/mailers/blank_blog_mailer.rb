class BlankBlogMailer < CloudflareMailer
  default from: "Olly at Pagecord <hello@cfmail.pagecord.com>",
          reply_to: "Olly at Pagecord <olly@pagecord.com>"

  def removal_warning
    @user = params[:user]
    @blog = @user.blog
    @last_day = params[:last_day].strftime("%A %-d %B")

    mail to: @user.email, subject: "Your empty Pagecord blog (@#{@blog.subdomain}) will be deleted soon"
  end
end
