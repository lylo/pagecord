module AnnualsHelper
  def annual_to_announce
    return @annual_to_announce if defined?(@annual_to_announce)

    annual = Current.blog&.annual_to_announce if current_features.enabled?(:annual)
    @annual_to_announce = annual unless annual&.id.in?(Array(cookies.encrypted[:annual_banners_dismissed]))
  end

  # Domains may break after a dot, so a long one wraps between its parts.
  def annual_title(annual, as: :h1)
    size = annual.name.length > 24 ? "small" : (annual.name.length > 14 ? "medium" : "large")

    content_tag as, class: "annual-title annual-title-#{size}" do
      safe_join([ safe_join(annual.name.split(/(?<=\.)/), tag.wbr), " ", tag.em("annual") ])
    end
  end

  def annual_big_number(count)
    number = number_with_delimiter(count)
    tag.p number, class: token_list("annual-big", "annual-big-medium": number.length.in?(6..7), "annual-big-small": number.length > 7)
  end
end
