module HomeHelper
  def home_image_path(path, width:, quality: 82)
    asset_path(path)
  end

  def home_image_srcset(path, widths:, quality: 82)
  end
end
