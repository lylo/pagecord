class User::MarketingEmail < ApplicationRecord
  belongs_to :user

  enum :kind, { writing_nudge: "writing_nudge" }
end
