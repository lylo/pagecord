class CreateNotes < ActiveRecord::Migration[8.2]
  def change
    create_table :notes do |t|
      t.references :blog, null: false, foreign_key: true, index: false
      t.string :token, null: false
      t.string :text, null: false
      t.timestamps

      t.index :token, unique: true
      t.index [ :blog_id, :created_at ]
    end

    add_column :blogs, :notes_enabled, :boolean, default: false, null: false
  end
end
