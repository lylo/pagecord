class AddBlankBlogWarnedAtToUsers < ActiveRecord::Migration[8.2]
  def change
    add_column :users, :blank_blog_warned_at, :datetime
  end
end
