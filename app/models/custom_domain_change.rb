class CustomDomainChange < ApplicationRecord
  belongs_to :blog

  def released_at
    blog.custom_domain_changes.where(id: id.next..).minimum(:created_at)
  end
end
