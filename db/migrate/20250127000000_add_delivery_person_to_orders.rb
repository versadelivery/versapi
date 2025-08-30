class AddDeliveryPersonToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :delivery_person, :string
  end
end
