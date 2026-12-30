class Note < ApplicationRecord
  include Summarisable, Tokenable

  MAX_LENGTH = 280
  EDIT_WINDOW = 1.hour

  belongs_to :blog, touch: true

  normalizes :text, with: -> { it.squish }

  validates :text, presence: true, length: { maximum: MAX_LENGTH }
  validate :within_edit_window, on: :update, if: :text_changed?

  scope :latest_first, -> { order(created_at: :desc, id: :desc) }
  scope :oldest_first, -> { order(created_at: :asc, id: :asc) }

  def self.filtered_for_dynamic_variable(year: nil, sort: nil)
    notes = year.present? ? for_year(year) : all
    sort.to_s == "asc" ? notes.oldest_first : notes.latest_first
  end

  def self.for_year(year)
    parsed_year = Integer(year, exception: false)
    return none unless parsed_year&.between?(1, 9999)

    where(created_at: Time.zone.local(parsed_year).all_year)
  end

  def to_param
    token
  end

  def text_summary
    without_links(text).squish
  end

  def display_title
    summary.presence || "Untitled"
  end

  def editable?
    created_at.after?(EDIT_WINDOW.ago)
  end

  private

    def within_edit_window
      errors.add(:text, "can only be edited for an hour after posting") unless editable?
    end
end
