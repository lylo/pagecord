class EmailChangeMailer < CloudflareMailer
  def verify
    @email_change_request = params[:email_change_request]
    @user = @email_change_request.user
    @new_email = @email_change_request.new_email

    mail(
      to: @new_email,
      subject: "Verify your new Pagecord email address"
    )
  end

  def changed
    @blog = params[:user].blog
    @old_email = params[:old_email]
    @new_email = params[:new_email]

    mail(
      to: @old_email,
      reply_to: "Olly at Pagecord <olly@pagecord.com>",
      subject: "Your Pagecord email address was changed"
    )
  end
end
