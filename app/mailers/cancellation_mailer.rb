class CancellationMailer < CloudflareMailer
  helper :routing

  default from: "Olly at Pagecord <hello@cfmail.pagecord.com>",
          reply_to: "Olly at Pagecord <olly@pagecord.com>"

  def subscriber_cancellation
    subscription = params[:user].subscription

    if (ends_at = subscription&.next_billed_at)
      @ended = subscription.lapsed?
      @ends_on = ends_at.strftime("%-d %B %Y")
      @domain_ends_on = (ends_at + Subscribable::CUSTOM_DOMAIN_GRACE_PERIOD.days).strftime("%-d %B %Y")
    end

    send_email
  end

  def free_account_cancellation
    send_email
  end

  private

    def send_email
      @user = params[:user]
      @blog = @user.blog
      @reason_paragraph = reason_paragraph

      mail to: @user.email, subject: "Pagecord - sorry to see you go"
    end

    def reason_paragraph
      cancellation = @user.cancellations.last

      reason, question = case cancellation&.reason
      when "moving_platform"
        [ "You mentioned you were moving to another platform.", "I'd love to know where you're heading, and what Pagecord could have done to make you stay." ]
      when "missing_feature"
        [ "You mentioned Pagecord was missing a feature you need.", "I'd love to know which one." ]
      when "not_writing"
        [ "You mentioned you're not writing much at the moment. That happens, but Pagecord is here if the writing habit comes back!", nil ]
      else
        [ nil, "If you have a moment, I'd love to hear what didn't work for you – it really helps me improve Pagecord." ]
      end

      follow_up = cancellation&.feedback.present? ? "Thanks for the note you left when you cancelled – it's genuinely useful." : question
      [ reason, follow_up ].compact.join(" ")
    end
end
