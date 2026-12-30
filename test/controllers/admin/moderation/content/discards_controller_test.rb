require "test_helper"

class Admin::Moderation::Content::DiscardsControllerTest < ActionDispatch::IntegrationTest
  include AuthenticatedTest, PasskeyTest

  setup do
    login_as_admin users(:joel)
  end

  test "discards the post" do
    post_record = content_moderations(:flagged_spam).post

    post admin_moderation_content_discard_path(post_record.token)

    assert_redirected_to admin_moderation_content_index_path
    assert post_record.reload.discarded?
  end

  test "discarding a blog's home page stops it being the home page" do
    page = posts(:about)
    page.blog.update!(home_page_id: page.id)

    post admin_moderation_content_discard_path(page.token)

    assert_nil page.blog.reload.home_page_id
  end
end
