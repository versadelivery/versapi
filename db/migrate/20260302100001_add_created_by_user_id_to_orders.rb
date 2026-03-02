class AddCreatedByUserIdToOrders < ActiveRecord::Migration[8.0]
  def change
    add_reference :orders, :created_by_user, foreign_key: { to_table: :users }, null: true
  end
end
