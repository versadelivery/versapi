class AddOrderTypeAvailabilityToShopDeliveryConfigs < ActiveRecord::Migration[8.0]
  def change
    add_column :shop_delivery_configs, :accepts_delivery, :boolean, default: true, null: false
    add_column :shop_delivery_configs, :accepts_pickup, :boolean, default: true, null: false
  end
end
