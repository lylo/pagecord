class Admin::PasskeyChallengesController < Admin::BaseController
  skip_before_action :require_admin_session

  def create
    render json: { challenge: Passkey::Challenge.new(session).issue }
  end
end
