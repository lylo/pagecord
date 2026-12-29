module Blog::Notes
  extend ActiveSupport::Concern

  included do
    has_many :notes, dependent: :destroy
  end

  def accepts_notes?
    notes_enabled? && user.features.include?("notes")
  end
end
