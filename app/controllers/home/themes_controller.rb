class Home::ThemesController < ApplicationController
  include PubliclyCached

  layout "home"

  before_action { cache_publicly(maxage: 1.hour) }

  def index
    @themes = CommunityTheme.all
  end

  def show
    @theme = CommunityTheme.find(params[:id])
  end
end
