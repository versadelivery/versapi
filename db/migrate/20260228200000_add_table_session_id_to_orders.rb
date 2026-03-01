class AddTableSessionIdToOrders < ActiveRecord::Migration[8.0]
  def change
    add_reference :orders, :table_session, null: true, foreign_key: true
  end
end
