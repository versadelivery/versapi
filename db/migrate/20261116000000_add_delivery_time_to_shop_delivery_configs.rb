class AddDeliveryTimeToShopDeliveryConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_configs, :delivery_time_min, :integer, default: 30
    add_column :shop_delivery_configs, :delivery_time_max, :integer, default: 45
  end
end
