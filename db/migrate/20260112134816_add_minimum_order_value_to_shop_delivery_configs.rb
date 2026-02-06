class AddMinimumOrderValueToShopDeliveryConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_configs, :minimum_order_value, :float
  end
end
