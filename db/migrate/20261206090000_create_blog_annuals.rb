class CreateBlogAnnuals < ActiveRecord::Migration[8.2]
  def change
    create_table :blog_annuals do |t|
      t.references :blog, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.integer :year, null: false
      t.jsonb :stats, null: false, default: {}
      t.timestamps
    end

    add_index :blog_annuals, [ :blog_id, :year ], unique: true
  end
end
