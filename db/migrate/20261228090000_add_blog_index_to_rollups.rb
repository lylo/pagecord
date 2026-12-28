class AddBlogIndexToRollups < ActiveRecord::Migration[8.2]
  disable_ddl_transaction!

  def change
    add_index :rollups, "(dimensions->>'blog_id'), name, interval, time",
      name: "index_rollups_on_blog_id_and_name_and_interval_and_time", algorithm: :concurrently
  end
end
