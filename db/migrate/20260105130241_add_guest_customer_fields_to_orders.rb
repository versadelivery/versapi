class AddGuestCustomerFieldsToOrders < ActiveRecord::Migration[8.0]
  def change
    add_column :orders, :customer_name, :string
    add_column :orders, :customer_phone, :string
  end
end
