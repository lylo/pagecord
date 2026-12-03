class AdminMailer < CloudflareMailer
  def blog_review_digest(count)
    @count = count

    mail(
      to: "hello@pagecord.com",
      subject: "Blog review: #{@count} #{"blog".pluralize(@count)} waiting"
    )
  end

  def content_moderation_digest(count)
    @count = count

    mail(
      to: "hello@pagecord.com",
      subject: "Flagged posts: #{@count} #{"post".pluralize(@count)} to review"
    )
  end

  def deliverability_digest(count, warning = nil)
    @count = count
    @warning = warning

    mail(
      to: "hello@pagecord.com",
      subject: "Deliverability: #{@warning || "#{@count} #{"address".pluralize(@count)} to review"}"
    )
  end
end
