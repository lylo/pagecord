require "test_helper"

class UnsubscribesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:vivian)
    @user.update!(marketing_consent: true)
    @token = @user.generate_token_for(:unsubscribe)
  end

  test "show asks before unsubscribing" do
    get unsubscribe_path(@token)

    assert_response :success
    assert @user.reload.marketing_consent?
  end

  test "create withdraws consent and leaves the Pagecord newsletter" do
    post unsubscribe_path(@token)

    assert_response :success
    assert_not @user.reload.marketing_consent?
    assert_nil @user.newsletter_subscriber
  end

  test "an unknown token goes home" do
    post unsubscribe_path("nonsense")

    assert_redirected_to root_path
  end
end
