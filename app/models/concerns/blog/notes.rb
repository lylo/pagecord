module Blog::Notes
  extend ActiveSupport::Concern

  included do
    has_many :notes, dependent: :destroy
  end
end
