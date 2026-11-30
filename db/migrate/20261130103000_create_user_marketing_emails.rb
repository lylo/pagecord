class CreateUserMarketingEmails < ActiveRecord::Migration[8.2]
  def change
    create_table :user_marketing_emails do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :kind, null: false
      t.timestamps
    end

    add_index :user_marketing_emails, [ :user_id, :kind ], unique: true
  end
end
