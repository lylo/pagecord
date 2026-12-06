module Blog::Annuals
  extend ActiveSupport::Concern

  included do
    has_many :annuals, class_name: "Blog::Annual", dependent: :destroy
  end

  def annual_to_announce
    annuals.where(created_at: 6.weeks.ago..).order(:year).last
  end
end
