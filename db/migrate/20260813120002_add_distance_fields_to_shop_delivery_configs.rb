class AddDistanceFieldsToShopDeliveryConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_configs, :price_per_km, :float
    add_column :shop_delivery_configs, :base_fee, :float
    add_column :shop_delivery_configs, :max_delivery_distance_km, :float
  end
end
