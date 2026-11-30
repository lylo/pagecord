class WelcomeMailerPreview < ActionMailer::Preview
  def welcome_email
    WelcomeMailer.with(user: User.first).welcome_email
  end
end
