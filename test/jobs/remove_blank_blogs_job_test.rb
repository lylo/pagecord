require "test_helper"

class RemoveBlankBlogsJobTest < ActiveJob::TestCase
  include ActionMailer::TestHelper

  setup do
    travel_to Time.current.utc.change(hour: 4, min: 45)
    @user = users(:unengaged)
    @user.update_columns(created_at: 200.days.ago)
  end

  test "warns a free account whose blog has been empty for six months" do
    assert_emails(1) { RemoveBlankBlogsJob.perform_now }

    assert_equal [ @user.email ], ActionMailer::Base.deliveries.last.to
    assert_match 30.days.from_now.strftime("%A %-d %B"), ActionMailer::Base.deliveries.last.text_part.body.to_s
    assert_equal Time.current, @user.reload.blank_blog_warned_at
  end

  test "leaves accounts under six months old alone" do
    @user.update_columns(created_at: 170.days.ago)

    assert_no_emails { RemoveBlankBlogsJob.perform_now }
  end

  test "warns only once" do
    RemoveBlankBlogsJob.perform_now

    assert_no_emails do
      travel(10.days) { RemoveBlankBlogsJob.perform_now }
    end
  end

  test "leaves an account unwarned when its email fails" do
    BlankBlogMailer.any_instance.stubs(:removal_warning).raises(Net::OpenTimeout)

    RemoveBlankBlogsJob.perform_now

    assert_nil @user.reload.blank_blog_warned_at
  end

  test "removes a still empty account the day after the last day its email named" do
    RemoveBlankBlogsJob.perform_now

    travel(30.days) { RemoveBlankBlogsJob.perform_now }
    assert @user.reload.kept?

    travel(31.days) { RemoveBlankBlogsJob.perform_now }
    assert @user.reload.discarded?
    assert AccountTombstone.find_by!(user_id: @user.id).inactive?
  end

  test "keeps an account that saved a draft after the warning" do
    @user.update_columns(blank_blog_warned_at: 32.days.ago)
    @user.blog.all_posts.create!(title: "Hello", content: "First thoughts", status: :draft)

    RemoveBlankBlogsJob.perform_now

    assert @user.reload.kept?
    assert_nil @user.blank_blog_warned_at
  end

  test "keeps an account that added a bio after the warning" do
    @user.update_columns(blank_blog_warned_at: 32.days.ago)
    @user.blog.update!(bio: "Back soon")

    RemoveBlankBlogsJob.perform_now

    assert @user.reload.kept?
    assert_nil @user.blank_blog_warned_at
  end

  test "warns afresh an account that wrote after its warning and later deleted everything" do
    @user.update_columns(blank_blog_warned_at: 32.days.ago)
    post = @user.blog.all_posts.create!(title: "Hello", content: "First thoughts", status: :draft)
    RemoveBlankBlogsJob.perform_now
    post.destroy!

    assert_emails(1) { RemoveBlankBlogsJob.perform_now }
    assert @user.reload.kept?
  end

  test "warns a restored account afresh instead of removing it again" do
    @user.update_columns(blank_blog_warned_at: 32.days.ago)
    RemoveBlankBlogsJob.perform_now
    @user.reload.undiscard!

    assert_emails(1) { RemoveBlankBlogsJob.perform_now }
    assert @user.reload.kept?
  end
end
