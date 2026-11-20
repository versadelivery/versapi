class AllowNullTableSessionOpenedBy < ActiveRecord::Migration[8.0]
  def change
    change_column_null :table_sessions, :opened_by_id, true
  end
end
