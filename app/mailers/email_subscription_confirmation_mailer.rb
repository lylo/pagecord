class EmailSubscriptionConfirmationMailer < NewsletterMailer
  include RoutingHelper
  layout "mailer_minimal"
  helper RoutingHelper

  def confirm
    @subscriber = params[:subscriber]

    headers["List-Unsubscribe"] = "<#{email_subscriber_unsubscribe_url_for(@subscriber)}>"

    blog = @subscriber.blog

    I18n.with_locale(blog.locale) do
      mail(
        to: @subscriber.email,
        from: email_address_with_name("hello@notifications.pagecord.com", blog.display_name),
        subject: I18n.t("email_subscribers.mailers.confirmation.subject", blog_name: blog.display_name)
      )
    end
  end
end
