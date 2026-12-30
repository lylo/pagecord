class AllowCancellationsWithoutAReason < ActiveRecord::Migration[8.2]
  def change
    change_column_null :cancellations, :reason, true
  end
end
