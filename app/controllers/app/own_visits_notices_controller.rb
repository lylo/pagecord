class App::OwnVisitsNoticesController < App::BaseController
  def destroy
    cookies.permanent.encrypted[:own_visits_notice_dismissed] = true

    respond_to do |format|
      format.html { redirect_to app_analytics_path }
      format.turbo_stream { render turbo_stream: turbo_stream.remove("own_visits_notice") }
    end
  end
end
