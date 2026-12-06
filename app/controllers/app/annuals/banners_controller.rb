class App::Annuals::BannersController < App::BaseController
  include AnnualScoped

  def destroy
    cookies.encrypted[:annual_banners_dismissed] = { value: [ *cookies.encrypted[:annual_banners_dismissed], @annual.id ], expires: 1.year }

    respond_to do |format|
      format.html { redirect_to app_root_path }
      format.turbo_stream { render turbo_stream: turbo_stream.remove("annual_banner") }
    end
  end
end
