class Note < ApplicationRecord
  include Tokenable

  MAX_LENGTH = 140
  EDIT_WINDOW = 1.hour

  belongs_to :blog, touch: true

  normalizes :text, with: -> { it.squish }

  validates :text, presence: true, length: { maximum: MAX_LENGTH }
  validate :within_edit_window, on: :update, if: :text_changed?

  scope :latest_first, -> { order(created_at: :desc, id: :desc) }

  def to_param
    token
  end

  def editable?
    created_at.after?(EDIT_WINDOW.ago)
  end

  private

    def within_edit_window
      errors.add(:text, "can only be edited for an hour after posting") unless editable?
    end
end
