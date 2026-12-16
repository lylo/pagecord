class BlankBlogMailerPreview < ActionMailer::Preview
  def removal_warning
    BlankBlogMailer.with(user: User.first, last_day: 30.days.from_now.to_date).removal_warning
  end
end
