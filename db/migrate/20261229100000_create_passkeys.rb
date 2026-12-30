class CreatePasskeys < ActiveRecord::Migration[8.2]
  def change
    create_table :passkeys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :external_id, null: false, index: { unique: true }
      t.string :public_key, null: false
      t.bigint :sign_count, null: false, default: 0
      t.timestamps
    end
  end
end
