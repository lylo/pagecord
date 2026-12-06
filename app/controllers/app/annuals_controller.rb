class App::AnnualsController < App::BaseController
  include AnnualScoped

  layout "annual"

  def show
  end
end
