class MarketingMailerPreview < ActionMailer::Preview
  def onboarding_follow_up
    MarketingMailer.with(user: User.find_by(onboarding_state: "account_created") || User.first).onboarding_follow_up
  end

  def no_content_follow_up
    MarketingMailer.with(user: User.find_by(onboarding_state: "account_created") || User.first).no_content_follow_up
  end
end
