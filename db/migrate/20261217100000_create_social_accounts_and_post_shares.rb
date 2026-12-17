class CreateSocialAccountsAndPostShares < ActiveRecord::Migration[8.2]
  def change
    create_table :blog_social_accounts do |t|
      t.references :blog, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :platform, null: false
      t.string :uid, null: false
      t.string :handle, null: false
      t.text :secret, null: false
      t.boolean :automatic, null: false, default: true
      t.datetime :unauthorized_at
      t.timestamps
    end

    add_index :blog_social_accounts, [ :blog_id, :platform ], unique: true

    create_table :post_shares do |t|
      t.references :post, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :social_account, foreign_key: { to_table: :blog_social_accounts, on_delete: :nullify }
      t.string :platform, null: false
      t.string :url
      t.string :error
      t.datetime :due_at, null: false
      t.datetime :delivered_at
      t.datetime :cancelled_at
      t.timestamps
    end

    add_index :post_shares, [ :post_id, :platform ], unique: true
  end
end
