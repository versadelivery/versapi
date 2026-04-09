class AddDeliveryPersonUserIdToOrders < ActiveRecord::Migration[8.0]
  def change
    add_reference :orders, :delivery_person_user, foreign_key: { to_table: :users }, null: true
  end
end
