class AddTokenIndexToEmailSubscribers < ActiveRecord::Migration[8.2]
  disable_ddl_transaction!

  def change
    add_index :email_subscribers, :token, unique: true, algorithm: :concurrently
  end
end
