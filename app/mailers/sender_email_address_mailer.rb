class SenderEmailAddressMailer < CloudflareMailer
  def verify
    @sender_email_address = params[:sender_email_address]
    @blog = @sender_email_address.blog

    mail(
      to: @sender_email_address.email,
      subject: "Verify your sender email address for the Pagecord blog #{@blog.subdomain}"
    )
  end
end
