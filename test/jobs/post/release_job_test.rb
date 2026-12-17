require "test_helper"

class Post::ReleaseJobTest < ActiveJob::TestCase
  test "is dropped when the post has been deleted" do
    post = blogs(:joel).posts.create!(title: "scheduled", content: "later", published_at: 1.hour.from_now)
    post.destroy

    assert_nothing_raised do
      perform_enqueued_jobs(only: Post::ReleaseJob)
    end
  end
end
