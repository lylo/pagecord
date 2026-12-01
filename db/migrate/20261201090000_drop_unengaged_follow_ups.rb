class DropUnengagedFollowUps < ActiveRecord::Migration[8.2]
  def change
    drop_table :unengaged_follow_ups, if_exists: true do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.datetime :sent_at, null: false

      t.timestamps
    end
  end
end
