class CreateBlogSnippets < ActiveRecord::Migration[8.2]
  def change
    create_table :blog_snippets do |t|
      t.references :blog, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.text :html, null: false

      t.timestamps
      t.index [ :blog_id, :name ], unique: true
    end
  end
end
