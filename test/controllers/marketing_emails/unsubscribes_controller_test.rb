require "test_helper"

class MarketingEmails::UnsubscribesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:vivian)
    @user.update!(marketing_consent: true)
    @token = @user.generate_token_for(:marketing_email_unsubscribe)
  end

  test "show asks before unsubscribing" do
    get marketing_email_unsubscribe_path(@token)

    assert_response :success
    assert @user.reload.marketing_consent?
  end

  test "create withdraws consent" do
    post marketing_email_unsubscribe_path(@token)

    assert_response :success
    assert_not @user.reload.marketing_consent?
  end

  test "an unknown token goes home" do
    post marketing_email_unsubscribe_path("nonsense")

    assert_redirected_to root_path
  end
end
