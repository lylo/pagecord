class AccessRequests::VerificationsController < ApplicationController
  def show
    access_request = AccessRequest.login.active.pending.find_by_token(params[:token]) ||
                     AccessRequest.login.active.recently_accepted.find_by_token(params[:token])
    return redirect_to root_path unless access_request

    @user = access_request.user
    return redirect_to sessions_closed_path if @user.discarded?

    if !@user.verified? && access_request.pending?
      @user.verify!

      WelcomeMailer.with(user: @user, price: localised_price).welcome_email.deliver_later
      MarketingAutomation::AddContactJob.perform_later(@user.id)
      PlausibleEventJob.perform_later("Signup verified", url: root_url, user_agent: request.user_agent.to_s, ip: request.ip)
    end

    access_request.accept! if access_request.pending?

    sign_in @user

    redirect_to session.delete(:return_to) || app_posts_path
  end
end
