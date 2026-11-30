class AddUserToEmailSubscribers < ActiveRecord::Migration[8.2]
  def change
    add_reference :email_subscribers, :user, foreign_key: true, index: { unique: true }
  end
end
