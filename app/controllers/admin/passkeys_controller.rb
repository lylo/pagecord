class Admin::PasskeysController < Admin::BaseController
  layout "app"

  skip_before_action :require_admin_session
  before_action :require_enrolment_link

  def new
  end

  def create
    if Current.user.add_passkey(params.expect(:credential), challenge: Passkey::Challenge.new(session).take)
      redirect_to new_admin_session_path, notice: "Passkey added. Use it to open admin."
    else
      redirect_to new_admin_passkey_path(token: params[:token]), alert: "That passkey couldn't be added. Please try again."
    end
  end

  private

    def require_enrolment_link
      redirect_to new_admin_session_path unless User.find_by_token_for(:passkey_enrolment, params[:token].to_s) == Current.user
    end
end
