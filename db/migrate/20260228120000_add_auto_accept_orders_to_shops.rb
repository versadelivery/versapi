class AddAutoAcceptOrdersToShops < ActiveRecord::Migration[8.0]
  def change
    add_column :shops, :auto_accept_orders, :boolean, default: false, null: false
  end
end
