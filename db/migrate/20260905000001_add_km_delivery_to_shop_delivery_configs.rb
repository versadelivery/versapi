class AddKmDeliveryToShopDeliveryConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_configs, :latitude, :decimal, precision: 10, scale: 7
    add_column :shop_delivery_configs, :longitude, :decimal, precision: 10, scale: 7
    add_column :shop_delivery_configs, :location_address, :string
    add_column :shop_delivery_configs, :max_delivery_distance_km, :decimal, precision: 6, scale: 2
  end
end
