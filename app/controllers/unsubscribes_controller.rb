class UnsubscribesController < ApplicationController
  layout "letter"

  skip_forgery_protection only: :create
  before_action :set_user

  def show
  end

  def create
    @user.update!(marketing_consent: false)
    render :show
  end

  private

    def set_user
      @user = User.find_by_token_for(:unsubscribe, params[:token])
      redirect_to root_path unless @user
    end
end
