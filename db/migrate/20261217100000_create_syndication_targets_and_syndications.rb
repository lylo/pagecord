class CreateSyndicationTargetsAndSyndications < ActiveRecord::Migration[8.2]
  def change
    create_table :blog_syndication_targets do |t|
      t.references :blog, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :service, null: false
      t.string :uid, null: false
      t.string :handle, null: false
      t.text :secret, null: false
      t.boolean :automatic, null: false, default: true
      t.datetime :unauthorized_at
      t.timestamps
    end

    add_index :blog_syndication_targets, [ :blog_id, :service ], unique: true

    create_table :post_syndications do |t|
      t.references :post, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :target, foreign_key: { to_table: :blog_syndication_targets, on_delete: :nullify }
      t.string :service, null: false
      t.string :url
      t.string :error
      t.datetime :due_at, null: false
      t.datetime :delivered_at
      t.datetime :cancelled_at
      t.timestamps
    end

    add_index :post_syndications, [ :post_id, :service ], unique: true
  end
end
