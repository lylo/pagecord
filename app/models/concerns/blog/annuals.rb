module Blog::Annuals
  extend ActiveSupport::Concern

  included do
    has_many :annuals, class_name: "Blog::Annual", dependent: :destroy
  end

  # A year's annual is announced until Twelfth Night, 5 January.
  def annual_to_announce
    annuals.find_by(year: 5.days.ago.year)
  end
end
